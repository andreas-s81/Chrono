import ChronoCore
import Foundation

/// Words and symbols for the day-off kinds and the Days Off card (spec schedule D26–D31), shared by the Schedule
/// card, the timeline, the footer and the menu bar.
enum DayOffStrings {
    static func name(_ kind: DayOffKind) -> String {
        switch kind {
        case .vacation: String(localized: "Vacation", bundle: .module)
        case .sick: String(localized: "Sick day", bundle: .module)
        case .timeOffInLieu: String(localized: "Time off in lieu", bundle: .module)
        }
    }

    /// The short form for chips and the footer: "TOIL" for time off in lieu.
    static func chip(_ kind: DayOffKind) -> String {
        switch kind {
        case .timeOffInLieu: String(localized: "TOIL", bundle: .module)
        default: name(kind)
        }
    }

    static func symbol(_ kind: DayOffKind) -> String {
        switch kind {
        case .vacation: "sun.max"
        case .sick: "cross.case"
        case .timeOffInLieu: "clock.arrow.circlepath"
        }
    }

    /// "0h / 8h · TOIL", "Mon 3 Aug – Fri 14 Aug · Vacation": two parts of one line.
    static func joined(_ first: String, _ second: String) -> String {
        String(localized: "\(first) · \(second)", bundle: .module)
    }

    static func marked(_ ratio: String, kind: DayOffKind) -> String { joined(ratio, chip(kind)) }

    // The card.
    static var title: String { String(localized: "Days Off", bundle: .module) }
    static var subtitle: String { String(localized: "Vacation, sick days and time off in lieu", bundle: .module) }
    static var add: String { String(localized: "Add…", bundle: .module) }
    static var remove: String { String(localized: "Remove", bundle: .module) }
    static func removeLabel(_ row: String) -> String { String(localized: "Remove \(row)", bundle: .module) }
    static var none: String { String(localized: "No days off marked yet", bundle: .module) }
    static func count(_ kind: String, _ count: Int) -> String {
        String(localized: "\(kind) \(count)", bundle: .module)
    }
    static func failed(_ reason: String) -> String {
        String(localized: "Couldn't change the days off. \(reason)", bundle: .module)
    }
    static var failedTitle: String { String(localized: "Days off weren't saved", bundle: .module) }

    // The sheet.
    static var sheetTitle: String { String(localized: "Add Days Off", bundle: .module) }
    static var kind: String { String(localized: "Kind", bundle: .module) }
    static var mark: String { String(localized: "Mark Days", bundle: .module) }
    static var nothingToMark: String {
        String(localized: "No day in this range can be marked.", bundle: .module)
    }
    static func willBeMarked(_ days: String) -> String { String(localized: "\(days) will be marked", bundle: .module) }
    static func skips(_ parts: [String], locale: Locale) -> String {
        String(localized: "skips \(parts.formatted(.list(type: .and).locale(locale)))", bundle: .module)
    }
    static func outsideWorkweek(_ days: String) -> String {
        String(localized: "\(days) outside your workweek", bundle: .module)
    }
    static func skippedDay(_ date: String, reason: DaySkipReason) -> String {
        let why =
            switch reason {
            case .publicHoliday: String(localized: "public holiday", bundle: .module)
            case .noTarget: String(localized: "target set to 0", bundle: .module)
            case .notWorkday: String(localized: "not a workday", bundle: .module)
            }
        return SharedStrings.withDetail(date, why)
    }
    static func entriesExist(_ days: String) -> String {
        String(localized: "Entries exist on \(days)", bundle: .module)
    }
}
