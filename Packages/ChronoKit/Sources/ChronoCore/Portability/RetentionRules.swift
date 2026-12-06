import Foundation

/// Which snapshots to remove (spec data-portability D4).
public enum RetentionRules {
    /// The automatic snapshots beyond the policy's count or age. Manual and "Before restore" snapshots are never
    /// listed, and neither is the newest snapshot of any kind, so a long absence or a short "keep" can't leave
    /// you with none.
    public static func removals(
        from snapshots: [Snapshot], policy: BackupPolicy, now: Date
    ) -> [Snapshot] {
        let newestFirst = snapshots.sorted { ($0.date, $0.name) > ($1.date, $1.name) }
        guard let newest = newestFirst.first else { return [] }
        let automatic = newestFirst.filter(\.kind.isAutomatic)
        // Calendar days in UTC, the time zone snapshot names use, so a DST change can't move the cutoff by an hour.
        let cutoff = SnapshotName.utcCalendar.date(byAdding: .day, value: -BackupPolicy.maximumAgeDays, to: now) ?? now
        var removed: [Snapshot] = []
        for (index, snapshot) in automatic.enumerated() where snapshot.id != newest.id {
            let tooMany = policy.keepLast.map { index >= $0 } ?? false
            let tooOld = policy.pruneOlderThanDays && snapshot.date < cutoff
            if tooMany || tooOld { removed.append(snapshot) }
        }
        return removed
    }
}
