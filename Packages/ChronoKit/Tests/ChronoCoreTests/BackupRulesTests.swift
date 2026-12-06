import Foundation
import Testing

@testable import ChronoCore

@Suite("Backup policy, schedule and retention (spec data-portability D3, D4)")
struct BackupRulesTests {
    private func snapshot(_ kind: SnapshotKind, _ date: Date) -> Snapshot {
        Snapshot(name: SnapshotName.make(kind: kind, at: date), date: date, kind: kind, byteCount: 1_000)
    }

    // MARK: Policy

    @Test("The standard policy is daily, keep 30, prune after 90 days")
    func standard() {
        #expect(BackupPolicy.standard == BackupPolicy(frequency: .daily, keepLast: 30, pruneOlderThanDays: true))
        #expect(BackupPolicy.keepChoices == [14, 30, 60])
    }

    @Test("A policy round-trips, including 'keep all'")
    func roundTrip() throws {
        for policy in [
            BackupPolicy.standard, BackupPolicy(frequency: .onQuit, keepLast: nil, pruneOlderThanDays: false),
        ] {
            let data = try JSONEncoder().encode(policy)
            #expect(try JSONDecoder().decode(BackupPolicy.self, from: data) == policy)
        }
    }

    @Test("A stored policy with missing or unknown parts falls back to the standard for them")
    func tolerant() throws {
        func decode(_ json: String) throws -> BackupPolicy {
            try JSONDecoder().decode(BackupPolicy.self, from: Data(json.utf8))
        }
        #expect(try decode("{}") == .standard)
        #expect(try decode(#"{"frequency":"fortnightly","keepLast":7}"#).frequency == .daily)
        #expect(try decode(#"{"frequency":"hourly"}"#).keepLast == 30)
        #expect(try decode(#"{"keepLast":null}"#).keepLast == nil)
        #expect(try decode(#"{"keepLast":"many"}"#).keepLast == 30)
        #expect(try decode(#"{"pruneOlderThanDays":false}"#).pruneOlderThanDays == false)
    }

    @Test("Each frequency makes snapshots of its own kind")
    func kinds() {
        #expect(BackupFrequency.allCases.map(\.kind) == [.hourly, .daily, .weekly, .quit])
    }

    // MARK: Schedule

    @Test("With no automatic snapshot a timed frequency is due now, and On Quit never")
    func firstRun() {
        for frequency in [BackupFrequency.hourly, .daily, .weekly] {
            #expect(BackupSchedule.isDue(frequency, snapshots: [], now: dec(7, 9), calendar: berlin))
            #expect(BackupSchedule.nextDue(frequency, snapshots: [], now: dec(7, 9), calendar: berlin) == dec(7, 9))
        }
        #expect(!BackupSchedule.isDue(.onQuit, snapshots: [], now: dec(7, 9), calendar: berlin))
        #expect(BackupSchedule.nextDue(.onQuit, snapshots: [], now: dec(7, 9), calendar: berlin) == nil)
    }

    @Test("Hourly: due 60 minutes after the last one, not before")
    func hourly() {
        let last = [snapshot(.hourly, dec(7, 9, 30))]
        #expect(
            BackupSchedule.nextDue(.hourly, snapshots: last, now: dec(7, 9, 40), calendar: berlin) == dec(7, 10, 30))
        #expect(!BackupSchedule.isDue(.hourly, snapshots: last, now: dec(7, 10, 29), calendar: berlin))
        #expect(BackupSchedule.isDue(.hourly, snapshots: last, now: dec(7, 10, 30), calendar: berlin))
    }

    @Test("Daily: once per local calendar day, due at the next midnight")
    func daily() {
        let last = [snapshot(.daily, dec(7, 23, 50))]
        #expect(!BackupSchedule.isDue(.daily, snapshots: last, now: dec(7, 23, 59), calendar: berlin))
        #expect(BackupSchedule.nextDue(.daily, snapshots: last, now: dec(7, 23, 55), calendar: berlin) == dec(8, 0))
        #expect(BackupSchedule.isDue(.daily, snapshots: last, now: dec(8, 0, 10), calendar: berlin))
        let early = [snapshot(.daily, dec(7, 0, 5))]
        #expect(!BackupSchedule.isDue(.daily, snapshots: early, now: dec(7, 20), calendar: berlin))
    }

    @Test("Daily, with the Mac asleep for days: overdue, and only the one is made")
    func missedDays() {
        let last = [snapshot(.daily, dec(2, 9))]
        #expect(BackupSchedule.isDue(.daily, snapshots: last, now: dec(7, 9), calendar: berlin))
        let after = last + [snapshot(.daily, dec(7, 9))]
        #expect(!BackupSchedule.isDue(.daily, snapshots: after, now: dec(7, 9, 1), calendar: berlin))
    }

    @Test("Weekly: due seven days after the last one")
    func weekly() {
        let last = [snapshot(.weekly, dec(1, 9))]
        #expect(BackupSchedule.nextDue(.weekly, snapshots: last, now: dec(2, 9), calendar: berlin) == dec(8, 9))
        #expect(!BackupSchedule.isDue(.weekly, snapshots: last, now: dec(8, 8), calendar: berlin))
        #expect(BackupSchedule.isDue(.weekly, snapshots: last, now: dec(8, 9), calendar: berlin))
    }

    @Test("Only automatic snapshots count, of any automatic kind: a manual one postpones nothing")
    func measuredFromAutomatic() {
        let snapshots = [snapshot(.manual, dec(7, 9)), snapshot(.restore, dec(7, 9, 5)), snapshot(.weekly, dec(3, 9))]
        #expect(BackupSchedule.isDue(.daily, snapshots: snapshots, now: dec(7, 10), calendar: berlin))
        let switched = [snapshot(.hourly, dec(7, 9, 30))]
        #expect(!BackupSchedule.isDue(.daily, snapshots: switched, now: dec(7, 10), calendar: berlin))
        #expect(!BackupSchedule.isDue(.weekly, snapshots: switched, now: dec(7, 10), calendar: berlin))
    }

    @Test("A snapshot dated in the future (the clock was set back) doesn't postpone backups")
    func futureSnapshot() {
        let last = [snapshot(.hourly, dec(20, 9))]
        #expect(BackupSchedule.nextDue(.hourly, snapshots: last, now: dec(7, 9), calendar: berlin) == dec(7, 10))
    }

    // MARK: Retention

    private func dailies(_ count: Int, endingAt end: Date) -> [Snapshot] {
        (0..<count).map { snapshot(.daily, end.addingTimeInterval(-TimeInterval($0) * 86_400)) }
    }

    @Test("Keep the last N automatic snapshots, remove the older ones")
    func count() {
        let all = dailies(20, endingAt: dec(7, 9))
        let policy = BackupPolicy(frequency: .daily, keepLast: 14, pruneOlderThanDays: false)
        let removed = RetentionRules.removals(from: all, policy: policy, now: dec(7, 10))
        #expect(removed == Array(all[14...]))
    }

    @Test("Keep all keeps everything younger than the age limit; older ones go when pruning by age is on")
    func age() {
        let now = dec(7, 10)
        let old = snapshot(.daily, now.addingTimeInterval(-91 * 86_400))
        let borderline = snapshot(.daily, now.addingTimeInterval(-89 * 86_400))
        let recent = snapshot(.daily, dec(6, 9))
        let all = [recent, borderline, old]
        let on = BackupPolicy(frequency: .daily, keepLast: nil, pruneOlderThanDays: true)
        #expect(RetentionRules.removals(from: all, policy: on, now: now) == [old])
        let off = BackupPolicy(frequency: .daily, keepLast: nil, pruneOlderThanDays: false)
        #expect(RetentionRules.removals(from: all, policy: off, now: now).isEmpty)
    }

    @Test("A snapshot exactly 90 calendar days old is kept; a second older goes")
    func ageBoundary() throws {
        let now = dec(7, 10)
        let cutoff = try #require(
            SnapshotName.utcCalendar.date(byAdding: .day, value: -BackupPolicy.maximumAgeDays, to: now))
        let atCutoff = snapshot(.daily, cutoff)
        let older = snapshot(.daily, cutoff.addingTimeInterval(-1))
        let newest = snapshot(.daily, dec(6, 9))
        let policy = BackupPolicy(frequency: .daily, keepLast: nil, pruneOlderThanDays: true)
        #expect(RetentionRules.removals(from: [newest, atCutoff, older], policy: policy, now: now) == [older])
    }

    @Test("Manual and 'before restore' snapshots are never removed and don't count toward the number")
    func exempt() {
        let manual = (0..<5).map { snapshot(.manual, dec(1 + $0, 9)) }
        let safety = snapshot(.restore, dec(1, 10))
        let automatic = dailies(3, endingAt: dec(7, 9))
        let policy = BackupPolicy(frequency: .daily, keepLast: 2, pruneOlderThanDays: true)
        let removed = RetentionRules.removals(from: manual + [safety] + automatic, policy: policy, now: dec(7, 10))
        #expect(removed == [automatic[2]])
    }

    @Test("The newest snapshot is never removed, however old, so a long absence leaves one")
    func newestStays() {
        let now = dec(7, 10)
        let ancient = (0..<4).map { snapshot(.daily, now.addingTimeInterval(-TimeInterval(200 + $0) * 86_400)) }
        let policy = BackupPolicy(frequency: .daily, keepLast: 14, pruneOlderThanDays: true)
        #expect(RetentionRules.removals(from: ancient, policy: policy, now: now) == Array(ancient[1...]))
        let zero = BackupPolicy(frequency: .daily, keepLast: 0, pruneOlderThanDays: false)
        let recent = dailies(3, endingAt: dec(7, 9))
        #expect(RetentionRules.removals(from: recent, policy: zero, now: now) == Array(recent[1...]))
        #expect(RetentionRules.removals(from: [], policy: policy, now: now).isEmpty)
    }

    @Test("When a manual snapshot is the newest, all old automatic ones may go")
    func newestManual() {
        let now = dec(7, 10)
        let manual = snapshot(.manual, dec(7, 9))
        let old = dailies(2, endingAt: now.addingTimeInterval(-100 * 86_400))
        let policy = BackupPolicy(frequency: .daily, keepLast: nil, pruneOlderThanDays: true)
        #expect(
            RetentionRules.removals(from: [manual] + old, policy: policy, now: now).map(\.id).sorted()
                == old.map(\.id).sorted())
    }
}
