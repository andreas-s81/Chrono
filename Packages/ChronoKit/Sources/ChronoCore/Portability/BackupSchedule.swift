import Foundation

/// When the next automatic snapshot is due (spec data-portability D3). Measured from the newest **automatic**
/// snapshot of any kind, so changing the frequency never creates a backlog.
public enum BackupSchedule {
    private static let weekDays = 7

    /// The newest automatic snapshot, not later than `now` (a clock set back must not postpone backups).
    private static func lastAutomatic(_ snapshots: [Snapshot], now: Date) -> Date? {
        snapshots.filter(\.kind.isAutomatic).map(\.date).max().map { min($0, now) }
    }

    /// Whether a snapshot should be made now. `onQuit` is never due while Chrono runs.
    public static func isDue(
        _ frequency: BackupFrequency, snapshots: [Snapshot], now: Date, calendar: Calendar
    ) -> Bool {
        guard let due = nextDue(frequency, snapshots: snapshots, now: now, calendar: calendar) else { return false }
        return due <= now
    }

    /// When the next snapshot is due: `now` or earlier when overdue or when there is none yet; `nil` for `onQuit`.
    public static func nextDue(
        _ frequency: BackupFrequency, snapshots: [Snapshot], now: Date, calendar: Calendar
    ) -> Date? {
        if frequency == .onQuit { return nil }
        guard let last = lastAutomatic(snapshots, now: now) else { return now }
        switch frequency {
        case .hourly:
            return calendar.date(byAdding: .hour, value: 1, to: last)
        case .daily:
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last))
        case .weekly:
            return calendar.date(byAdding: .day, value: weekDays, to: last)
        case .onQuit:
            return nil
        }
    }
}
