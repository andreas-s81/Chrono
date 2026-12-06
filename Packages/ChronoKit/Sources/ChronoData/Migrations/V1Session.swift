import Foundation
import GRDB

/// The timing part of a v1 `activeSession` row, read before migration "v2" rebuilds the table.
///
/// v1 kept only the total active time, so the paused time can't be placed exactly. It is restored as one block
/// that keeps the active time unchanged (spec timer-core, "Copying a v1 session"):
/// - running: the paused total becomes one `manual` pause `[firstStartedAt + accumulated, resumedAt]`;
/// - paused: `pausedSince = firstStartedAt + accumulated`, with no pauses.
struct V1Session {
    let firstStartedAt: Date
    let accumulated: TimeInterval
    let resumedAt: Date?

    /// The v1 row, if a session exists.
    static func fetch(_ db: Database) throws -> V1Session? {
        guard
            let row = try Row.fetchOne(
                db, sql: "SELECT firstStartedAt, accumulatedSeconds, resumedAt FROM activeSession")
        else { return nil }
        let seconds = try row.decode(Int64.self, forColumn: "accumulatedSeconds")
        return V1Session(
            firstStartedAt: try row.decode(Date.self, forColumn: "firstStartedAt"), accumulated: TimeInterval(seconds),
            resumedAt: try row.decode(Date?.self, forColumn: "resumedAt"))
    }

    /// Writes the v2 timing of the session into the rebuilt tables.
    func restore(_ db: Database) throws {
        let activeEnd = firstStartedAt.addingTimeInterval(accumulated)
        guard let resumedAt else {
            try db.execute(sql: "UPDATE activeSession SET pausedSince = ?", arguments: [activeEnd])
            return
        }
        guard resumedAt > activeEnd else { return }  // no paused time to place
        try db.execute(
            sql: "INSERT INTO activeSessionPause (id, startedAt, endedAt, kind) VALUES (?, ?, ?, 'manual')",
            arguments: [UUID().uuidString, activeEnd, resumedAt])
    }
}
