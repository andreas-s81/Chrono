import ChronoCore
import Foundation

@testable import ChronoData

/// A migrated on-disk database in its own temporary folder, with a few entries, and a backup store over it.
struct BackupFixture {
    let folder: URL
    var databaseURL: URL { folder.appendingPathComponent("chrono.sqlite") }
    let backups: URL
    let database: AppDatabase
    let store: FileBackupStore
    let stores: Stores

    init(entries: Int = 3) async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        backups = folder.appendingPathComponent("Backups")
        database = try AppDatabase.onDisk(at: folder.appendingPathComponent("chrono.sqlite"))
        store = FileBackupStore(database: database, folder: backups, restoreFolder: folder)
        stores = database.stores(time: FixedTimeSource(.testReference))
        let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await stores.tags.insert(tag)
        for index in 0..<entries {
            try await stores.entries.insert(
                makeEntry("Entry \(index)", at: TimeInterval(index) * 7_200, tags: [tag]))
        }
    }

    var files: [String] {
        let listed =
            (try? FileManager.default.contentsOfDirectory(atPath: backups.path(percentEncoded: false))) ?? []
        return listed.sorted()  // best-effort: a missing folder lists nothing
    }
}
