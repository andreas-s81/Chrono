import Foundation

/// Text that more than one module shows, so each has one catalog entry.
enum SharedStrings {
    /// A name with a detail after it in brackets, such as a country and its code.
    static func withDetail(_ main: String, _ detail: String) -> String {
        String(localized: "\(main) (\(detail))", bundle: .module)
    }

    /// `40.0`, for sentences that name the unit themselves.
    static func hours(_ duration: Duration, locale: Locale) -> String {
        (duration / .hours(1)).formatted(.number.precision(.fractionLength(1)).locale(locale))
    }

    static var weeklyTarget: String { String(localized: "Weekly Target", bundle: .module) }
    static var weekly: String { String(localized: "Weekly", bundle: .module) }
    static var recording: String { String(localized: "Recording", bundle: .module) }
    /// "50m / 10m", "6h 40m / 8h".
    static func ratio(_ first: String, _ second: String) -> String {
        String(localized: "\(first) / \(second)", bundle: .module)
    }
    /// "2026–2027", "Mon–Fri".
    static func span(_ first: String, _ last: String) -> String {
        String(localized: "\(first)–\(last)", bundle: .module)
    }
    static var cancel: String { String(localized: "Cancel", bundle: .module) }
    static var start: String { String(localized: "Start", bundle: .module) }
    static var ok: String { String(localized: "OK", bundle: .module) }
    static var quickPresets: String { String(localized: "Quick Presets", bundle: .module) }
    static var view: String { String(localized: "View", bundle: .module) }
    static var timer: String { String(localized: "Timer", bundle: .module) }
    static func deduct(_ amount: String) -> String { String(localized: "Deduct \(amount)", bundle: .module) }
    static var hoursUnit: String { String(localized: "hrs", bundle: .module) }
    static func of(_ total: String) -> String { String(localized: "of \(total)", bundle: .module) }
    /// A place with no value.
    static var noValue: String { String(localized: "—", bundle: .module) }
    static var manual: String { String(localized: "Manual", bundle: .module) }
    static var none: String { String(localized: "None", bundle: .module) }
    /// "Dec 25 (−8.0h)": a label and the time a holiday takes off.
    static func reduced(_ label: String, by amount: String) -> String {
        String(localized: "\(label) (−\(amount))", bundle: .module)
    }
}
