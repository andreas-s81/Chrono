import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Spec data-portability criterion 8 (Debug build, this Mac): a snapshot and a JSON export of 10,000 entries.
@Suite("Portability performance", .serialized, .timeLimit(.minutes(2)))
struct PortabilityPerformanceTests {
    private static let entryCount = 10_000

    @Test("A snapshot of 10,000 entries and their JSON export each take under a second")
    func snapshotAndExport() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let database = try AppDatabase.onDisk(at: folder.appendingPathComponent("chrono.sqlite"))
        let stores = database.stores(time: FixedTimeSource(.testReference))
        let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await stores.tags.insert(tag)
        let entries = (0..<Self.entryCount).map { index in
            makeEntry("Entry \(index)", at: Double(index) * 3_600, length: 1_800, tags: [tag])
        }
        try await database.writer.write { db in
            for entry in entries { try GRDBEntryStore.insert(entry, at: .testReference, db) }
        }
        let backups = FileBackupStore(
            database: database, folder: folder.appendingPathComponent("Backups"), restoreFolder: folder)
        try await backups.create(kind: .manual, at: .testReference.addingTimeInterval(-1))  // warm-up

        let snapshotStarted = ContinuousClock.now
        let snapshot = try await backups.create(kind: .manual, at: .testReference)
        let snapshotTime = ContinuousClock.now - snapshotStarted

        let exportStarted = ContinuousClock.now
        let all = try await stores.entries.entries(overlapping: DateInterval(start: .distantPast, end: .distantFuture))
        let tags = try await stores.tags.tags(includeArchived: true)
        let input = ExportInput(
            entries: all, tags: tags, range: nil, exportedAt: .testReference, calendar: Calendar(identifier: .gregorian)
        )
        let json = ExportEncoder.json(input, options: ExportOptions())
        let exportTime = ContinuousClock.now - exportStarted

        print("PERF snapshot 10k: \(snapshotTime) (\(snapshot.byteCount) bytes), JSON export: \(exportTime)")
        #expect(all.count == Self.entryCount)
        #expect(json.utf8.count > Self.entryCount)
        #expect(snapshotTime < .seconds(1) * budgetScale)
        #expect(exportTime < .seconds(1) * budgetScale)
    }
}
