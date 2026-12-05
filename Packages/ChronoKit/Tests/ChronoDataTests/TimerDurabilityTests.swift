import ChronoCore
import Foundation
import Testing

@testable import ChronoData

/// Spec criterion 4: the session survives quit and reopen, and its clock is computed from saved timestamps.
@Suite("Timer durability", .timeLimit(.minutes(1)))
struct TimerDurabilityTests {
    private static let reopenedAfter: TimeInterval = 9 * 3_600 + 30 * 60

    /// A fresh on-disk database file in its own temporary folder.
    private func temporaryDatabaseURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("chrono.sqlite")
    }

    /// Saves `session` through a first connection, drops it, then loads through a second one opened later.
    private func reopen(after saving: ActiveSession) async throws -> (ActiveSession?, TimerService) {
        let url = try temporaryDatabaseURL()
        do {
            let first = GRDBActiveSessionStore(
                database: try AppDatabase.onDisk(at: url), time: FixedTimeSource(.testReference))
            try await first.save(saving)
        }
        let later = FixedTimeSource(Date.testReference.addingTimeInterval(Self.reopenedAfter))
        let store = GRDBActiveSessionStore(database: try AppDatabase.onDisk(at: url), time: later)
        return (try await store.load(), TimerService(activeSession: store, time: later))
    }

    @Test("A running session reopened 9h 30m later shows 9h 30m minus its pauses")
    func running() async throws {
        let session = makeSession()
        let (loaded, service) = try await reopen(after: session)
        let reloaded = try #require(loaded)
        #expect(reloaded == session)
        let later = Date.testReference.addingTimeInterval(Self.reopenedAfter)
        #expect(TimerRules.activeDuration(of: reloaded, at: later) == .seconds(Self.reopenedAfter) - .minutes(2))
        let entry = try await service.commit()
        #expect(entry.activeDuration == .seconds(Self.reopenedAfter) - .minutes(2))
        #expect(entry.pauses == session.pauses)
    }

    @Test("A paused session reopened later still shows its paused value")
    func paused() async throws {
        let session = TimerRules.pause(makeSession(), at: Date.testReference.addingTimeInterval(3_600))
        let (loaded, service) = try await reopen(after: session)
        let reloaded = try #require(loaded)
        #expect(reloaded == session)
        let later = Date.testReference.addingTimeInterval(Self.reopenedAfter)
        #expect(TimerRules.activeDuration(of: reloaded, at: later) == .hours(1) - .minutes(2))
        #expect(try await service.commit().endedAt == session.pausedSince)
    }
}
