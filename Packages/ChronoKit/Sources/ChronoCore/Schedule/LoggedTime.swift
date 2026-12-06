import Foundation

/// "Logged today" (spec schedule D21): entries that start today, plus the current session if it started today.
public enum LoggedTime {
    public static func today(entries: [TimeEntry], session: ActiveSession?, at now: Date, calendar: Calendar)
        -> Duration
    {
        guard let day = calendar.dateInterval(of: .day, for: now) else { return .zero }
        let committed = entries.filter { EntryRules.startsIn($0, day) }.reduce(.zero) { $0 + $1.activeDuration }
        guard let session, session.firstStartedAt >= day.start, session.firstStartedAt < day.end else {
            return committed
        }
        return committed + TimerRules.activeDuration(of: session, at: now)
    }
}
