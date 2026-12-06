import Foundation
import Synchronization

/// A `sleep` for tests that a test steps by hand: a loop that sleeps through it stays asleep until `step()`. The loop
/// then takes one turn at a moment the test chooses, so the test never changes what the loop reads while it reads it.
/// The duration asked for is ignored. Cancelling a sleeper wakes it with `CancellationError`, like `Task.sleep`.
public final class ManualSleep: Sendable {
    private struct State {
        var sleepers: [UUID: CheckedContinuation<Void, any Error>] = [:]
        /// Waiting for the next call to `sleep`.
        var turnWaiters: [CheckedContinuation<Void, Never>] = []
        var sleepCount = 0
    }

    private let state = Mutex(State())

    public init() {}

    /// How many times `sleep` was called: the turns the loop has finished.
    public var sleepCount: Int { state.withLock(\.sleepCount) }

    /// Whether a loop is asleep here now.
    public var isOccupied: Bool { state.withLock { !$0.sleepers.isEmpty } }

    /// Pass as the `sleep` of the code under test.
    public func sleep(for _: Duration) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (sleeper: CheckedContinuation<Void, any Error>) in
                // Under the lock: a cancel that came first has set the flag before its handler takes the lock.
                let turns = state.withLock { state -> [CheckedContinuation<Void, Never>]? in
                    guard !Task.isCancelled else { return nil }
                    state.sleepers[id] = sleeper
                    state.sleepCount += 1
                    defer { state.turnWaiters = [] }
                    return state.turnWaiters
                }
                guard let turns else { return sleeper.resume(throwing: CancellationError()) }
                for turn in turns { turn.resume() }
            }
        } onCancel: {
            state.withLock { $0.sleepers.removeValue(forKey: id) }?.resume(throwing: CancellationError())
        }
    }

    /// Returns once a loop is asleep here: at once if one is, else when one next sleeps.
    public func untilAsleep() async {
        await withCheckedContinuation { (turn: CheckedContinuation<Void, Never>) in
            let asleep = state.withLock { state in
                if state.sleepers.isEmpty { state.turnWaiters.append(turn) }
                return !state.sleepers.isEmpty
            }
            if asleep { turn.resume() }
        }
    }

    /// One whole turn: waits until the loop is asleep, wakes it, and returns when it is asleep again. A loop that
    /// stops instead of sleeping again leaves this waiting; the suite's time limit ends the test.
    public func step() async {
        await untilAsleep()
        await withCheckedContinuation { (turn: CheckedContinuation<Void, Never>) in
            let woken = state.withLock { state in
                state.turnWaiters.append(turn)
                defer { state.sleepers = [:] }
                return Array(state.sleepers.values)
            }
            for sleeper in woken { sleeper.resume() }
        }
    }
}
