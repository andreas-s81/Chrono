import Foundation

/// A day that can't be marked, and why (spec schedule D28).
public struct DaySkip: Sendable, Equatable {
    public var day: DayKey
    public var reason: DaySkipReason

    public init(day: DayKey, reason: DaySkipReason) {
        self.day = day
        self.reason = reason
    }
}

/// What marking a range would do, for the sheet's preview line (spec schedule D30).
public struct DayOffPlan: Sendable, Equatable {
    /// The days that would be marked.
    public var markable: [DayKey]
    /// The days left out, with the reason.
    public var skipped: [DaySkip]
    /// How many of `markable` already have entries.
    public var daysWithEntries: Int

    public init(markable: [DayKey], skipped: [DaySkip], daysWithEntries: Int) {
        self.markable = markable
        self.skipped = skipped
        self.daysWithEntries = daysWithEntries
    }
}

extension DailyTargetService {
    /// What marking `range` would do with the saved schedule, the cached holidays and the overrides.
    public func planDaysOff(in range: ClosedRange<DayKey>) async throws -> DayOffPlan {
        let settings = await ScheduleRepository.load(from: stores.settings).settings
        let adjustments = TargetAdjustments(
            holidays: try await holidays(in: range, settings: settings),
            overrides: try await stores.targetOverrides.overrides(in: range))
        let expanded = DayOffRules.expand(
            range, settings: settings, adjustments: adjustments, firstWeekday: calendar.firstWeekday)
        return DayOffPlan(
            markable: expanded.markable, skipped: expanded.skipped.map { DaySkip(day: $0.day, reason: $0.reason) },
            daysWithEntries: try await daysWithEntries(among: expanded.markable))
    }

    /// How many of `days` have an entry that started on them (the day an entry belongs to, data-portability D7).
    public func daysWithEntries(among days: [DayKey]) async throws -> Int {
        guard let first = days.min(), let last = days.max(),
            let start = first.noon(in: calendar).flatMap({ calendar.dateInterval(of: .day, for: $0)?.start }),
            let end = last.noon(in: calendar).flatMap({ calendar.dateInterval(of: .day, for: $0)?.end })
        else { return 0 }
        let entries = try await stores.entries.entries(overlapping: DateInterval(start: start, end: end))
        let withEntries = Set(entries.map { DayKey($0.startedAt, calendar: calendar) })
        return days.filter { withEntries.contains($0) }.count
    }
}
