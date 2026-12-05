import Foundation
import GRDB

@testable import ChronoData

/// v1 databases built in the test (plan: no binary fixtures): migrated to "v1" only, then filled with raw SQL that
/// can still set the v1-only columns (billable, `accumulatedSeconds`, `resumedAt`).
enum V1Fixtures {
    /// Two tags and one entry, shared by every fixture.
    static let base = """
        INSERT INTO tag (id, name, colorHex, isDefaultBillable, sortOrder, isArchived, createdAt) VALUES
          ('00000000-0000-0000-0000-0000000000A1', 'deepwork', '#ff6b35', 0, 0, 0, '2026-12-01 08:00:00.000'),
          ('00000000-0000-0000-0000-0000000000A2', 'interface', '#4ea8de', 1, 1, 0, '2026-12-01 08:00:00.000');
        INSERT INTO timeEntry (id, title, startedAt, endedAt, activeSeconds, isBillable, notes, createdAt, updatedAt)
          VALUES ('E1', 'Earlier', '2026-12-01 07:00:00.000', '2026-12-01 08:00:00.000', 3600, 1, NULL,
                  '2026-12-01 08:00:00.000', '2026-12-01 08:00:00.000');
        """

    /// Running since 09:00, 1h 30m active by 11:00 when it was last resumed: 30 min paused somewhere.
    static let runningWithPausedTime = """
        INSERT INTO activeSession (id, title, firstStartedAt, accumulatedSeconds, resumedAt, isBillable, notes)
          VALUES (1, 'Running', '2026-12-01 09:00:00.000', 5400, '2026-12-01 11:00:00.000', 1, 'n');
        """

    /// Paused after 1 h of active time since 09:00, tagged interface then deepwork.
    static let pausedWithTags = """
        INSERT INTO activeSession (id, title, firstStartedAt, accumulatedSeconds, resumedAt, isBillable, notes)
          VALUES (1, 'Paused', '2026-12-01 09:00:00.000', 3600, NULL, 0, NULL);
        INSERT INTO activeSessionTag (tagId, position) VALUES ('00000000-0000-0000-0000-0000000000A2', 0), ('00000000-0000-0000-0000-0000000000A1', 1);
        """

    /// Running since 09:00 and never paused.
    static let runningNeverPaused = """
        INSERT INTO activeSession (id, title, firstStartedAt, accumulatedSeconds, resumedAt, isBillable, notes)
          VALUES (1, 'Fresh', '2026-12-01 09:00:00.000', 0, '2026-12-01 09:00:00.000', 1, NULL);
        """

    /// The fixture tag ids, as stored (uppercase UUID text).
    static let deepworkID = "00000000-0000-0000-0000-0000000000A1"
    static let interfaceID = "00000000-0000-0000-0000-0000000000A2"

    /// A v1 file holding `base` plus `session`, opened the way the app opens it, which migrates it to the latest
    /// version.
    static func migrated(session: String = "") throws -> AppDatabase {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "chrono-v1-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "chrono.sqlite")
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
            try Migrations.migrator.migrate(queue, upTo: "v1")
            try queue.write { db in try db.execute(sql: base + session) }
            try queue.close()
        }
        return try AppDatabase.onDisk(at: url)
    }
}
