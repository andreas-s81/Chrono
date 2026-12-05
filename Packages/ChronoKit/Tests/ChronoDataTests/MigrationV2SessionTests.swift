import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// 2026-12-01 at `hour`:`minute` UTC, the clock the v1 fixtures are written in.
private func dec1(_ hour: Int, _ minute: Int = 0) throws -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
    return try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: hour, minute: minute)))
}

/// The migrated session, read through the real store so the test sees what the app will see.
private func migratedSession(_ fixture: String) async throws -> (ActiveSession?, AppDatabase) {
    let database = try V1Fixtures.migrated(session: fixture)
    let store = GRDBActiveSessionStore(database: database, time: FixedTimeSource(try dec1(12)))
    return (try await store.load(), database)
}

/// Active time from the v2 shape at `now`, computed here without `TimerRules`.
private func activeTime(of session: ActiveSession, at now: Date) -> TimeInterval {
    let end = session.pausedSince ?? now
    let paused = session.pauses.reduce(0) { $0 + $1.endedAt.timeIntervalSince($1.startedAt) }
    return end.timeIntervalSince(session.firstStartedAt) - paused
}

@Suite("Migration v2: the active session")
struct MigrationV2SessionTests {
    @Test("No v1 session: none after v2, and no pause rows")
    func noSession() async throws {
        let (session, database) = try await migratedSession("")
        #expect(session == nil)
        #expect(
            try await database.writer.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM activeSessionPause")
            } == 0)
    }

    @Test("A running v1 session's paused time becomes one manual pause, and active time is unchanged")
    func runningWithPausedTime() async throws {
        let (migrated, _) = try await migratedSession(V1Fixtures.runningWithPausedTime)
        let session = try #require(migrated)
        let pause = try #require(session.pauses.first)
        #expect(session.pauses.count == 1)
        #expect(pause.startedAt == (try dec1(10, 30)))
        #expect(pause.endedAt == (try dec1(11)))
        #expect(pause.kind == .manual)
        #expect(session.isRunning)
        #expect(session.title == "Running")
        #expect(session.notes == "n")
        // v1 at 12:00: 5,400 s accumulated + 1 h since the last resume.
        #expect(activeTime(of: session, at: try dec1(12)) == 5_400 + 3_600)
    }

    @Test("A paused v1 session is paused at the end of its active time, tags in order")
    func pausedWithTags() async throws {
        let (migrated, _) = try await migratedSession(V1Fixtures.pausedWithTags)
        let session = try #require(migrated)
        #expect(session.pausedSince == (try dec1(10)))
        #expect(session.pauses.isEmpty)
        #expect(session.tagIDs.map(\.uuidString) == [V1Fixtures.interfaceID, V1Fixtures.deepworkID])
        #expect(activeTime(of: session, at: try dec1(12)) == 3_600)
    }

    @Test("A v1 session that was never paused gets no pause")
    func runningNeverPaused() async throws {
        let (migrated, _) = try await migratedSession(V1Fixtures.runningNeverPaused)
        let session = try #require(migrated)
        #expect(session.pauses.isEmpty)
        #expect(session.isRunning)
        #expect(activeTime(of: session, at: try dec1(12)) == 10_800)
    }

    @Test("Entries, tags and links survive every fixture; no foreign key is broken")
    func everythingElseSurvives() throws {
        for fixture in [V1Fixtures.runningWithPausedTime, V1Fixtures.pausedWithTags, V1Fixtures.runningNeverPaused] {
            let database = try V1Fixtures.migrated(session: fixture)
            let (tags, entries, links, violations) = try database.writer.read { db in
                (
                    try String.fetchAll(db, sql: "SELECT name FROM tag ORDER BY sortOrder"),
                    try Int.fetchOne(db, sql: "SELECT activeSeconds FROM timeEntry WHERE id = 'E1'"),
                    try String.fetchAll(db, sql: "SELECT tagId FROM activeSessionTag ORDER BY position"),
                    try Row.fetchAll(db, sql: "PRAGMA foreign_key_check")
                )
            }
            #expect(tags == ["deepwork", "interface"])
            #expect(entries == 3_600)
            let expectedLinks =
                fixture == V1Fixtures.pausedWithTags ? [V1Fixtures.interfaceID, V1Fixtures.deepworkID] : []
            #expect(links == expectedLinks)
            #expect(violations.isEmpty)
        }
    }
}
