import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("Backup & Export view model (spec data-portability)", .timeLimit(.minutes(1)))
@MainActor
struct PortabilityViewModelTests {
    // MARK: Policy and history

    @Test("The policy is the standard one until chosen, is saved at once and read back")
    func policy() async throws {
        let harness = PortabilityHarness()
        await harness.model.load()
        #expect(harness.model.policy == .standard)
        await harness.model.choose(frequency: .weekly)
        await harness.model.choose(keepLast: nil)
        await harness.model.choose(pruneOlderThanDays: false)
        await harness.model.choose(pruneOlderThanDays: false)
        let expected = BackupPolicy(frequency: .weekly, keepLast: nil, pruneOlderThanDays: false)
        #expect(harness.model.policy == expected)
        #expect(try await harness.stores.settings.value(BackupPolicy.self, for: .backupPolicy) == expected)
        let again = PortabilityHarness(stores: harness.stores)
        await again.model.load()
        #expect(again.model.policy == expected)
    }

    @Test("A policy that can't be saved is reported")
    func policySaveFails() async throws {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession,
            settings: ReadOnlySettingsStore(base: memory.settings), targetOverrides: memory.targetOverrides,
            holidays: memory.holidays, daysOff: memory.daysOff)
        let harness = PortabilityHarness(stores: stores)
        await harness.model.choose(frequency: .hourly)
        #expect(harness.model.failure?.contains("backup settings") == true)
        #expect(harness.model.shownFailure == harness.model.failure)
        harness.model.dismissFailure()
        #expect(harness.model.failure == nil)
        #expect(harness.model.policy == .standard, "the stored policy didn't change, so the screen shows it again")
    }

    @Test("A policy that can't be read is reported, and the standard one shows")
    func policyReadFails() async {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession,
            settings: FailingSettingsStore(), targetOverrides: memory.targetOverrides, holidays: memory.holidays,
            daysOff: memory.daysOff)
        let harness = PortabilityHarness(stores: stores)
        await harness.model.load()
        #expect(harness.model.policy == .standard)
        #expect(harness.model.failure?.contains("read the backup settings") == true)
    }

    @Test("A save panel that fails is reported; cancelling it is not a failure")
    func saveFinished() {
        let harness = PortabilityHarness()
        harness.model.saveFinished(.failure(CocoaError(.userCancelled)))
        #expect(harness.model.failure == nil)
        harness.model.saveFinished(.success(URL(fileURLWithPath: "/tmp/chrono.json")))
        #expect(harness.model.failure == nil)
        harness.model.saveFinished(.failure(CocoaError(.fileWriteOutOfSpace)))
        #expect(harness.model.failure?.contains("save the file") == true)
    }

    @Test("Dismissing clears the scheduler's message too, so OK always closes the banner")
    func dismissSchedulerFailure() async throws {
        let harness = PortabilityHarness(failures: .init(create: true))
        let task = Task { await harness.scheduler.run() }
        defer {
            task.cancel()
            harness.alarm.ring()
        }
        await eventually { harness.scheduler.failure != nil }
        #expect(harness.model.shownFailure == harness.scheduler.failure)
        harness.model.dismissFailure()
        #expect(harness.model.shownFailure == nil)
    }

    @Test("The history lists the snapshots, newest first, with their total size")
    func history() async {
        let harness = PortabilityHarness(snapshots: [
            PortabilityHarness.snapshot(.daily, december(5)), PortabilityHarness.snapshot(.manual, december(6)),
        ])
        await harness.model.load()
        #expect(harness.model.snapshots.map(\.kind) == [.manual, .daily])
        #expect(harness.model.totalBytes == 2_000)
    }

    @Test("Run Backup Now makes a manual snapshot and shows it")
    func runNow() async {
        let harness = PortabilityHarness()
        await harness.model.runBackupNow()
        #expect(harness.model.snapshots.map(\.kind) == [.manual])
        #expect(!harness.model.isWorking)
        #expect(harness.model.failure == nil)
    }

    @Test("A failing backup is reported and the history stays as it was")
    func runNowFails() async {
        let harness = PortabilityHarness(failures: .init(create: true))
        await harness.model.runBackupNow()
        #expect(harness.model.failure?.contains("Couldn't make a backup") == true)
        #expect(harness.model.snapshots.isEmpty)
    }

    @Test("Deleting removes the snapshot; a failure is reported")
    func delete() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.manual, december(6))])
        await harness.model.load()
        let snapshot = try #require(harness.model.snapshots.first)
        await harness.backups.setFailures(.init(delete: true))
        await harness.model.delete(snapshot)
        #expect(harness.model.failure?.contains("delete") == true)
        #expect(harness.model.snapshots.count == 1)
        await harness.backups.setFailures(.init())
        await harness.model.delete(snapshot)
        #expect(harness.model.snapshots.isEmpty)
        #expect(harness.model.failure == nil)
    }

    @Test("A copy of a snapshot gives its bytes")
    func copy() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.manual, december(6))])
        await harness.model.load()
        let snapshot = try #require(harness.model.snapshots.first)
        #expect(await harness.model.copy(of: snapshot) == Data(snapshot.name.utf8))
        #expect(harness.model.failure == nil)
    }

    @Test("A restore applied at launch is announced, a refused one explains why")
    func notices() {
        #expect(PortabilityHarness(notice: nil).model.notice == nil)
        #expect(PortabilityHarness(notice: .restored).model.notice?.contains("restored") == true)
        #expect(PortabilityHarness(notice: .failed("no space")).model.notice?.contains("no space") == true)
    }

    @Test("The scheduler's failure shows when the screen has none of its own")
    func schedulerFailureShows() async throws {
        let harness = PortabilityHarness(failures: .init(create: true))
        let task = Task { await harness.scheduler.run() }
        defer {
            task.cancel()
            harness.alarm.ring()
        }
        await eventually(within: .seconds(30)) { harness.model.shownFailure != nil }
        #expect(harness.model.shownFailure?.contains("Couldn't make a backup") == true)
    }

    @Test("The range picker sets the export range; the custom dates start as the last week and count as days")
    func exportRange() {
        let harness = PortabilityHarness()
        let model = harness.model
        #expect(model.options.range == .allTime)
        #expect(model.customTo == december(7, 9))
        #expect(model.customFrom == december(1, 9))
        model.rangeChoice = .last30Days
        #expect(model.options.range == .last30Days)
        model.rangeChoice = .thisQuarter
        #expect(model.options.range == .thisQuarter)
        model.rangeChoice = .custom
        let first = DayKey(year: 2026, month: 12, day: 1)
        let last = DayKey(year: 2026, month: 12, day: 7)
        #expect(model.options.range == .custom(from: first, to: last))
        model.customFrom = december(3, 23)
        #expect(model.options.range == .custom(from: DayKey(year: 2026, month: 12, day: 3), to: last))
        model.rangeChoice = .allTime
        #expect(model.options.range == .allTime)
    }

    // MARK: Restore

    @Test("A restore asks first: the source is verified and nothing is staged or quit yet")
    func restoreAsks() async throws {
        let harness = PortabilityHarness()
        let snapshot = PortabilityHarness.snapshot(.daily, december(6))
        await harness.model.beginRestore(.snapshot(snapshot))
        let request = try #require(harness.model.restore)
        #expect(request.entryCount == 3)
        #expect(!request.replacesRunningSession)
        #expect(await harness.backups.isPrepared)
        #expect(!(await harness.backups.isStaged))
        #expect(harness.quits.count == 0)
    }

    @Test("A second restore while one is being prepared or asked about is ignored")
    func oneRestoreAtATime() async throws {
        let harness = PortabilityHarness()
        let first = PortabilityHarness.snapshot(.daily, december(6))
        await harness.model.beginRestore(.snapshot(first))
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(5))))
        #expect(harness.model.restore?.source == .snapshot(first), "the alert still describes the first file")
    }

    @Test("The request says when a running session would be replaced")
    func restoreNamesRunningSession() async throws {
        let harness = PortabilityHarness()
        try await harness.stores.activeSession.save(
            ActiveSession(title: "Now", firstStartedAt: december(7, 8)))
        await harness.model.beginRestore(.file(URL(fileURLWithPath: "/tmp/x.sqlite")))
        #expect(harness.model.restore?.replacesRunningSession == true)
    }

    @Test("Confirming makes the safety snapshot, stages the file and quits")
    func restoreConfirms() async {
        let harness = PortabilityHarness()
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(6))))
        await harness.model.confirmRestore()
        #expect(await harness.backups.isStaged)
        #expect(await harness.backups.madeKinds == [.restore])
        #expect(harness.quits.count == 1)
        #expect(harness.model.restore == nil)
    }

    @Test("Cancelling stages nothing and doesn't quit")
    func restoreCancels() async {
        let harness = PortabilityHarness()
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(6))))
        await harness.model.cancelRestore()
        #expect(harness.model.restore == nil)
        #expect(!(await harness.backups.isPrepared))
        #expect(!(await harness.backups.isStaged))
        #expect(harness.quits.count == 0)
    }

    @Test("A refused source shows why and offers no confirmation")
    func restoreRefused() async {
        let harness = PortabilityHarness(failures: .init(prepare: .newerSchema))
        await harness.model.beginRestore(.file(URL(fileURLWithPath: "/tmp/x.sqlite")))
        #expect(harness.model.restore == nil)
        #expect(harness.model.failure?.contains("newer version of Chrono") == true)
    }

    @Test("A failing safety snapshot stops the restore: nothing staged, no quit, a message")
    func restoreSafetyFails() async {
        let harness = PortabilityHarness(failures: .init(commit: true))
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(6))))
        await harness.model.confirmRestore()
        #expect(harness.quits.count == 0)
        #expect(!(await harness.backups.isStaged))
        #expect(harness.model.restore == nil)
        #expect(harness.model.failure?.contains("Couldn't start the restore") == true)
    }

    @Test("The request says when the backup holds a timer")
    func restoreNamesBackedUpTimer() async {
        let harness = PortabilityHarness()
        await harness.backups.setHasSession(true)
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(6))))
        #expect(harness.model.restore?.restoresSession == true)
    }

    @Test("A Cancel arriving while the restore is being staged changes nothing")
    func lateCancel() async {
        let harness = PortabilityHarness()
        await harness.model.beginRestore(.snapshot(PortabilityHarness.snapshot(.daily, december(6))))
        let confirming = Task { await harness.model.confirmRestore() }
        await eventually { harness.model.restore == nil }
        await harness.model.cancelRestore()
        await confirming.value
        #expect(await harness.backups.isStaged)
        #expect(harness.quits.count == 1)
    }

    @Test("Confirming without a request does nothing")
    func confirmWithoutRequest() async {
        let harness = PortabilityHarness()
        await harness.model.confirmRestore()
        #expect(harness.quits.count == 0)
    }

    // MARK: Export

    private func fill(_ harness: PortabilityHarness) async throws {
        let tag = ChronoCore.Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await harness.stores.tags.insert(tag)
        for (offset, day) in [(0, 7), (1, 6), (2, 1)].map({ ($0.0, $0.1) }) {
            let start = december(day, 9 + offset)
            try await harness.stores.entries.insert(
                TimeEntry(
                    title: "Entry \(day)", startedAt: start, endedAt: start.addingTimeInterval(3_600),
                    activeDuration: .hours(1), tagIDs: [tag.id]))
        }
        try await harness.stores.entries.insert(
            TimeEntry(
                title: "Last year", startedAt: december(1).addingTimeInterval(-86_400 * 400),
                endedAt: december(1).addingTimeInterval(-86_400 * 400 + 3_600), activeDuration: .hours(1)))
    }

    @Test("A JSON export of all time holds every entry and the tags, named for today")
    func exportAll() async throws {
        let harness = PortabilityHarness()
        try await fill(harness)
        let file = try #require(await harness.model.makeExport())
        #expect(file.fileName == "chrono-export-2026-12-07.json")
        #expect(file.format == .json)
        let root = try #require(JSONSerialization.jsonObject(with: file.data) as? [String: Any])
        #expect((root["entries"] as? [Any])?.count == 4)
        #expect((root["tags"] as? [Any])?.count == 1)
    }

    @Test("The days off in range are exported by their own day, and the include switches them off")
    func exportDaysOff() async throws {
        let harness = PortabilityHarness()
        try await harness.stores.daysOff.setDaysOff(.vacation, for: [DayKey(year: 2026, month: 12, day: 1)])
        try await harness.stores.daysOff.setDaysOff(
            .timeOffInLieu, for: [DayKey(year: 2026, month: 12, day: 7), DayKey(year: 2026, month: 11, day: 2)])
        harness.model.options = ExportOptions(
            range: .custom(from: DayKey(year: 2026, month: 12, day: 1), to: DayKey(year: 2026, month: 12, day: 31)))

        let file = try #require(await harness.model.makeExport())
        let root = try #require(JSONSerialization.jsonObject(with: file.data) as? [String: Any])
        let marked = try #require(root["daysOff"] as? [[String: String]])
        #expect(marked.map { $0["day"] } == ["2026-12-01", "2026-12-07"])

        harness.model.options.range = .allTime
        let all = try #require(await harness.model.makeExport())
        let allRoot = try #require(JSONSerialization.jsonObject(with: all.data) as? [String: Any])
        #expect((allRoot["daysOff"] as? [Any])?.count == 3)

        harness.model.options.includeDaysOff = false
        let off = try #require(await harness.model.makeExport())
        let offRoot = try #require(JSONSerialization.jsonObject(with: off.data) as? [String: Any])
        #expect(offRoot["daysOff"] == nil)
    }

    @Test("A range limits the export to entries that start inside it")
    func exportRange() async throws {
        let harness = PortabilityHarness()
        try await fill(harness)
        harness.model.options = ExportOptions(
            format: .csv,
            range: .custom(from: DayKey(year: 2026, month: 12, day: 6), to: DayKey(year: 2026, month: 12, day: 7)))
        let file = try #require(await harness.model.makeExport())
        let text = String(decoding: file.data, as: UTF8.self)
        #expect(file.fileName == "chrono-export-2026-12-07.csv")
        #expect(text.components(separatedBy: "\r\n").count == 4)
        #expect(!text.contains("Last year"))
        #expect(text.contains("Entry 7") && text.contains("Entry 6") && !text.contains("Entry 1,"))
    }

    @Test("Markdown and the last 30 days work the same way")
    func exportMarkdown() async throws {
        let harness = PortabilityHarness()
        try await fill(harness)
        harness.model.options = ExportOptions(format: .markdown, range: .last30Days, includeTags: false)
        let file = try #require(await harness.model.makeExport())
        let text = String(decoding: file.data, as: UTF8.self)
        #expect(file.fileName.hasSuffix(".md"))
        #expect(text.contains("## 2026-12-07") && !text.contains("Last year") && !text.contains("#deepwork"))
    }

    @Test("The SQLite export is a copy of the database")
    func exportSQLite() async throws {
        let harness = PortabilityHarness()
        harness.model.options = ExportOptions(format: .sqlite)
        let file = try #require(await harness.model.makeExport())
        #expect(file.data == Data("database".utf8))
        #expect(file.fileName == "chrono-export-2026-12-07.sqlite")
    }

    @Test("An export that can't read the data says so and gives nothing")
    func exportFails() async {
        let harness = PortabilityHarness(stores: InMemoryStores().withFailingTags)
        #expect(await harness.model.makeExport() == nil)
        #expect(harness.model.failure?.contains("Couldn't export") == true)
    }
}
