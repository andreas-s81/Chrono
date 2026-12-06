import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("Backup scheduler (spec data-portability D3, D4, D14)", .timeLimit(.minutes(1)))
@MainActor
struct BackupSchedulerTests {
    private func start(_ harness: PortabilityHarness, policy: BackupPolicy? = nil) async throws -> Task<Void, Never> {
        if let policy { try await harness.stores.settings.setValue(policy, for: .backupPolicy) }
        return Task { await harness.scheduler.run() }
    }

    private func finish(_ task: Task<Void, Never>, _ harness: PortabilityHarness) {
        task.cancel()
        harness.alarm.ring()
    }

    @Test("At launch a daily backup is made when none exists, then it sleeps until midnight")
    func firstRun() async throws {
        let harness = PortabilityHarness()
        let task = try await start(harness)
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        #expect(await harness.backups.madeKinds == [.daily])
        #expect(harness.scheduler.revision >= 1)
        #expect(harness.alarm.requested == [.hours(15)])
    }

    @Test("When today's backup exists nothing is made and it sleeps until the next due time")
    func notDue() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.daily, december(7, 6))])
        let task = try await start(harness)
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        #expect(await harness.backups.madeKinds.isEmpty)
        #expect(harness.alarm.requested == [.hours(15)])
    }

    @Test("After the sleep, past midnight, the next day's backup is made")
    func nextDay() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.daily, december(7, 6))])
        let task = try await start(harness)
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        harness.time.now = december(8, 0, 1)
        harness.alarm.ring()
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 2 }
        #expect(await harness.backups.madeKinds == [.daily])
    }

    @Test("Waking early makes nothing and goes back to sleep")
    func wakesEarly() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.hourly, december(7, 8, 30))])
        let task = try await start(
            harness, policy: BackupPolicy(frequency: .hourly, keepLast: nil, pruneOlderThanDays: false))
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        #expect(harness.alarm.requested == [.minutes(30)])
        harness.time.now = december(7, 9, 20)
        harness.alarm.ring()
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 2 }
        #expect(await harness.backups.madeKinds.isEmpty)
        #expect(harness.alarm.requested.last == .minutes(10))
    }

    @Test("A change of policy starts over under the new frequency")
    func policyChange() async throws {
        let harness = PortabilityHarness(snapshots: [PortabilityHarness.snapshot(.daily, december(7, 8))])
        let task = try await start(harness)
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        try await harness.stores.settings.setValue(
            BackupPolicy(frequency: .hourly, keepLast: 30, pruneOlderThanDays: true), for: .backupPolicy)
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 2 }
        #expect(await harness.backups.madeKinds == [.hourly])
        #expect(harness.alarm.requested.last == .hours(1))
    }

    @Test("With On Quit nothing is made and nothing sleeps while Chrono runs")
    func onQuit() async throws {
        let harness = PortabilityHarness()
        let task = try await start(
            harness, policy: BackupPolicy(frequency: .onQuit, keepLast: 14, pruneOlderThanDays: true))
        defer { finish(task, harness) }
        try await Task.sleep(for: .milliseconds(100))
        #expect(await harness.backups.madeKinds.isEmpty)
        #expect(harness.alarm.requested.isEmpty)
        await harness.scheduler.snapshotOnQuit()
        #expect(await harness.backups.madeKinds == [.quit])
    }

    @Test("Quitting makes no snapshot unless On Quit is chosen, and a failing one never throws")
    func quitOtherwise() async throws {
        let harness = PortabilityHarness()
        await harness.scheduler.snapshotOnQuit()
        #expect(await harness.backups.madeKinds.isEmpty)
        try await harness.stores.settings.setValue(
            BackupPolicy(frequency: .onQuit, keepLast: 14, pruneOlderThanDays: true), for: .backupPolicy)
        await harness.backups.setFailures(.init(create: true))
        await harness.scheduler.snapshotOnQuit()
        #expect(await harness.backups.madeKinds.isEmpty)
    }

    @Test("A failing backup is reported and retried after the delay; success clears the message")
    func failureAndRetry() async throws {
        let harness = PortabilityHarness(failures: .init(create: true))
        let task = try await start(harness)
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        #expect(harness.scheduler.failure?.contains("create failed") == true)
        #expect(harness.alarm.requested == [.minutes(15)])
        await harness.backups.setFailures(.init())
        harness.alarm.ring()
        await eventually(within: .seconds(30)) { harness.scheduler.failure == nil }
        #expect(await harness.backups.madeKinds == [.daily])
    }

    @Test("A policy that can't be read is reported; the standard one runs and cancelling stops it")
    func failingPolicyStream() async throws {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession,
            settings: FailingSettingsStore(), targetOverrides: memory.targetOverrides, holidays: memory.holidays,
            daysOff: memory.daysOff)
        let harness = PortabilityHarness(stores: stores)
        let task = Task { await harness.scheduler.run() }
        await eventually { harness.alarm.requested.count == 1 }
        #expect(harness.scheduler.failure?.contains("read the backup settings") == true)
        #expect(await harness.backups.madeKinds == [.daily])
        task.cancel()
        harness.alarm.ring()
        await task.value
    }

    @Test("Starting under a policy prunes what it says; cancelling stops everything")
    func pruneAndCancel() async throws {
        let old = (0..<20).map {
            PortabilityHarness.snapshot(.daily, december(7, 6).addingTimeInterval(-TimeInterval($0) * 86_400))
        }
        let harness = PortabilityHarness(snapshots: old)
        let task = try await start(
            harness, policy: BackupPolicy(frequency: .weekly, keepLast: 14, pruneOlderThanDays: false))
        await eventually(within: .seconds(30)) { harness.scheduler.revision >= 1 }
        #expect(await harness.backups.snapshots().count == 14)
        task.cancel()
        harness.alarm.ring()
        await task.value
        let before = harness.alarm.requested.count
        harness.alarm.ring()
        #expect(harness.alarm.requested.count == before)
    }

    @Test("A failing prune is reported")
    func pruneFailure() async throws {
        let old = (0..<5).map {
            PortabilityHarness.snapshot(.daily, december(7, 6).addingTimeInterval(-TimeInterval($0) * 86_400))
        }
        let harness = PortabilityHarness(snapshots: old, failures: .init(delete: true))
        let task = try await start(
            harness, policy: BackupPolicy(frequency: .weekly, keepLast: 2, pruneOlderThanDays: false))
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.scheduler.failure != nil }
        #expect(harness.scheduler.failure?.contains("remove old backups") == true)
    }

    @Test("An unreadable stored policy falls back to the standard one")
    func unreadablePolicy() async throws {
        let harness = PortabilityHarness()
        try await harness.stores.settings.setValue("not a policy", for: .backupPolicy)
        let task = Task { await harness.scheduler.run() }
        defer { finish(task, harness) }
        await eventually(within: .seconds(30)) { harness.alarm.requested.count == 1 }
        #expect(await harness.backups.madeKinds == [.daily])
    }
}
