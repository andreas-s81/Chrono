import ChronoCore
import Foundation
import Testing

@testable import ChronoData

/// The two backup stores: the SQLite-file one, and the in-memory fake the view-model tests rely on.
enum BackupStoreKind: String, CaseIterable, CustomTestStringConvertible {
    case file, inMemory

    var testDescription: String { rawValue }

    func make() async throws -> any BackupStore {
        switch self {
        case .file: try await BackupFixture().store
        case .inMemory: InMemoryBackupStore()
        }
    }
}

/// What view-model tests assume of `InMemoryBackupStore` holds for `FileBackupStore` too (spec data-portability).
@Suite("Backup store contract", .timeLimit(.minutes(1)))
struct BackupStoreContractTests {
    private static let moment = Date.testReference.addingTimeInterval(0.75)

    @Test(
        "A snapshot is dated to the whole second its name stands for, and is listed",
        arguments: BackupStoreKind.allCases)
    func createAndList(kind: BackupStoreKind) async throws {
        let store = try await kind.make()
        let made = try await store.create(kind: .manual, at: Self.moment)
        #expect(made.date == Date.testReference)
        #expect(SnapshotName.parse(made.name)?.date == made.date)
        #expect(made.kind == .manual)
        #expect(try await store.snapshots().map(\.name) == [made.name])
    }

    @Test(
        "Two snapshots in the same second get names a second apart, newest listed first",
        arguments: BackupStoreKind.allCases)
    func sameSecond(kind: BackupStoreKind) async throws {
        let store = try await kind.make()
        let first = try await store.create(kind: .daily, at: Self.moment)
        let second = try await store.create(kind: .daily, at: Self.moment)
        #expect(second.date == first.date.addingTimeInterval(1))
        #expect(try await store.snapshots().map(\.name) == [second.name, first.name])
    }

    @Test("Delete removes one snapshot; deleting it again fails", arguments: BackupStoreKind.allCases)
    func delete(kind: BackupStoreKind) async throws {
        let store = try await kind.make()
        let kept = try await store.create(kind: .daily, at: Self.moment)
        let gone = try await store.create(kind: .hourly, at: Self.moment.addingTimeInterval(3_600))
        try await store.delete(gone)
        #expect(try await store.snapshots() == [kept])
        await #expect(throws: BackupError.self) { try await store.delete(gone) }
    }

    @Test("Committing without a prepared restore fails and makes nothing", arguments: BackupStoreKind.allCases)
    func commitUnprepared(kind: BackupStoreKind) async throws {
        let store = try await kind.make()
        await #expect(throws: BackupError.self) { try await store.commitRestore(at: Self.moment) }
        #expect(try await store.snapshots().isEmpty)
    }

    @Test("Pruning keeps the newest automatic snapshots and every manual one", arguments: BackupStoreKind.allCases)
    func prune(kind: BackupStoreKind) async throws {
        let store = try await kind.make()
        let manual = try await store.create(kind: .manual, at: Self.moment)
        var dailies: [Snapshot] = []
        for day in 1...3 {
            dailies.append(
                try await store.create(kind: .daily, at: Self.moment.addingTimeInterval(Double(day) * 86_400)))
        }
        let policy = BackupPolicy(frequency: .daily, keepLast: 2, pruneOlderThanDays: false)
        let removed = try await store.prune(policy: policy, now: Self.moment.addingTimeInterval(4 * 86_400))
        #expect(removed == [dailies[0]])
        #expect(try await store.snapshots() == [dailies[2], dailies[1], manual])
    }
}
