import Foundation
import Synchronization

@testable import ChronoFeatures

/// Records what the label model asks to sleep, and wakes it when the test says.
final class Alarm: Sendable {
    private struct State {
        var requested: [Duration] = []
        var waiting: [CheckedContinuation<Void, any Error>] = []
    }

    private let state = Mutex(State())

    var requested: [Duration] { state.withLock(\.requested) }

    var sleep: StatusLabelViewModel.Sleep {
        { duration in
            try await withCheckedThrowingContinuation { continuation in
                self.state.withLock {
                    $0.requested.append(duration)
                    $0.waiting.append(continuation)
                }
            }
            try Task.checkCancellation()
        }
    }

    func ring() {
        let waiting = state.withLock { state in
            defer { state.waiting = [] }
            return state.waiting
        }
        for continuation in waiting { continuation.resume() }
    }
}
