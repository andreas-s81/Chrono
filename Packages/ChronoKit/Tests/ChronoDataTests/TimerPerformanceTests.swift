import ChronoCore
import Foundation
import Testing

@testable import ChronoData

/// Spec criterion 14 (Debug build, this Mac), on an on-disk database like the app's.
@Suite("Timer performance", .serialized, .measuredOnAMac, .timeLimit(.minutes(1)))
struct TimerPerformanceTests {
    private static let commandBudget: Duration = .milliseconds(50)
    private static let pauseCount = 1_000
    private static let entryCount = 10_000

    private func onDiskDatabase() throws -> AppDatabase {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try AppDatabase.onDisk(at: folder.appendingPathComponent("chrono.sqlite"))
    }

    /// A running session with `pauseCount` pauses of 10 s, one every minute, starting at `.testReference`.
    private func sessionWithManyPauses() -> ActiveSession {
        var session = ActiveSession(title: "Many pauses", firstStartedAt: .testReference)
        for index in 0..<Self.pauseCount {
            let start = Date.testReference.addingTimeInterval(Double(index) * 60 + 30)
            session.pauses.append(Pause(startedAt: start, endedAt: start.addingTimeInterval(10)))
        }
        return session
    }

    /// One pass over every command, each timed once, starting from a fresh session with many pauses.
    private func timeCommands(
        _ service: TimerService, store: GRDBActiveSessionStore, now: Date
    ) async throws -> [String: Duration] {
        try await store.save(sessionWithManyPauses())
        let free = DateInterval(start: now.addingTimeInterval(-300), duration: 60)
        var timings: [String: Duration] = [:]
        timings["pause"] = try await measure { _ = try await service.pause() }
        timings["resume"] = try await measure { _ = try await service.resume() }
        let edit = SessionEdit(session: .testReference, draft: SessionDraft(title: "Many pauses"), addedPauses: [free])
        timings["apply (add a pause)"] = try await measure { _ = try await service.apply(edit) }
        timings["updateDraft"] = try await measure { _ = try await service.updateDraft(SessionDraft(title: "Renamed")) }
        timings["removeIdle"] = try await measure {
            _ = try await service.removeIdle(from: now.addingTimeInterval(-60))
        }
        timings["commit"] = try await measure { _ = try await service.commit() }
        try await store.save(sessionWithManyPauses())
        timings["start (switch)"] = try await measure { _ = try await service.start(SessionDraft(title: "Next")) }
        try await service.discard()
        return timings
    }

    @Test("Criterion 14: every service command takes under 50 ms, with 1,000 pauses on the session")
    func commands() async throws {
        let database = try onDiskDatabase()
        let now = Date.testReference.addingTimeInterval(Double(Self.pauseCount) * 60 + 600)
        let time = FixedTimeSource(now)
        let store = GRDBActiveSessionStore(database: database, time: time)
        let service = TimerService(activeSession: store, time: time)

        // The fastest of several passes: the budget is about the commands, not about a busy moment on the Mac.
        var timings: [String: Duration] = [:]
        for _ in 0..<timingRuns {
            for (command, duration) in try await timeCommands(service, store: store, now: now) {
                timings[command] = min(timings[command] ?? duration, duration)
            }
        }

        print("PERF timer commands, \(Self.pauseCount) pauses: \(timings.sorted { $0.key < $1.key })")
        for (command, duration) in timings {
            #expect(duration < Self.commandBudget, "\(command) took \(duration)")
        }
    }

    @Test("Criterion 14: a one-year fetch of 10,000 entries with 3 pauses each takes under 150 ms")
    func yearWithPauses() async throws {
        let database = try onDiskDatabase()
        let perEntry = Double(2 * 365 * 86_400) / Double(Self.entryCount)
        let entries = (0..<Self.entryCount).map { index in
            var entry = makeEntry("Entry \(index)", at: Double(index) * perEntry, length: 1_800)
            entry.pauses = [300.0, 600, 900].map { offset in
                let start = entry.startedAt.addingTimeInterval(offset)
                return Pause(startedAt: start, endedAt: start.addingTimeInterval(60))
            }
            entry.activeDuration = .seconds(1_620)
            return entry
        }
        try await database.writer.write { db in
            for entry in entries { try GRDBEntryStore.insert(entry, at: .testReference, db) }
        }
        let store = GRDBEntryStore(database: database, time: FixedTimeSource(.testReference))
        let oneYear = interval(from: 0, length: 365 * 86_400)

        _ = try await store.entries(overlapping: oneYear)  // warm-up: first query compiles statements
        var fetched: [TimeEntry] = []
        let fetchTime = try await fastest { fetched = try await store.entries(overlapping: oneYear) }

        print("PERF 1-year fetch with pauses (\(fetched.count) entries): \(fetchTime)")
        #expect(fetched.count == 5_000)
        #expect(fetched.allSatisfy { $0.pauses.count == 3 })
        #expect(fetchTime < .milliseconds(150))
    }
}
