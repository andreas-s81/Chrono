import ChronoCore
import Foundation

/// The export range picker's entries (spec data-portability D7).
public enum ExportRangeChoice: Hashable, CaseIterable, Sendable {
    case allTime, last30Days, thisQuarter, custom
}

extension PortabilityViewModel {
    /// How many days before today the custom range starts: the last week, today included.
    static let defaultCustomSpanDays = 6

    static func defaultCustomSpan(now: Date, calendar: Calendar) -> (from: Date, to: Date) {
        (calendar.date(byAdding: .day, value: -defaultCustomSpanDays, to: now) ?? now, now)
    }

    /// Sets `options.range` from the picker and the custom dates, as days in the injected calendar.
    func applyRange() {
        switch rangeChoice {
        case .allTime: options.range = .allTime
        case .last30Days: options.range = .last30Days
        case .thisQuarter: options.range = .thisQuarter
        case .custom:
            options.range = .custom(
                from: DayKey(customFrom, calendar: calendar), to: DayKey(customTo, calendar: calendar))
        }
    }
}
