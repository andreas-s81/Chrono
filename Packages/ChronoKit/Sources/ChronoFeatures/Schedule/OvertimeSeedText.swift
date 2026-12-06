import ChronoCore
import Foundation

/// Typing the existing overtime (spec schedule D25): `37:20`, `-5:30`, or hours as a number (`37.5`, `-2,25`).
enum OvertimeSeedText {
    private static let minutesPerHour = 60
    private static let secondsPerMinute = 60.0
    private static let minuteDigits = 2

    /// `nil` when the text is neither; blank is zero. Rounded to a whole minute.
    static func duration(_ text: String, locale: Locale) -> Duration? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "−", with: "-")
        guard !trimmed.isEmpty else { return .zero }
        if trimmed.contains(":") { return clock(trimmed) }
        guard let hours = try? Double(trimmed, format: .number.locale(locale)), hours.isFinite else { return nil }
        let minutes = (hours * Double(minutesPerHour)).rounded()
        return .seconds(minutes * secondsPerMinute)
    }

    /// `37:20`, `-5:30`; nothing for zero.
    static func text(_ duration: Duration) -> String {
        let minutes = Int(duration.wholeSeconds) / Int(secondsPerMinute)
        guard minutes != 0 else { return "" }
        let (hours, rest) = (abs(minutes) / minutesPerHour, abs(minutes) % minutesPerHour)
        let padded = String(rest).leftPadded(to: minuteDigits)
        return "\(minutes < 0 ? "-" : "")\(hours):\(padded)"
    }

    private static func clock(_ text: String) -> Duration? {
        let negative = text.hasPrefix("-")
        let parts = text.drop { $0 == "-" || $0 == "+" }.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let hours = Int(parts[0]), let minutes = Int(parts[1]),
            (0..<minutesPerHour).contains(minutes), hours >= 0
        else { return nil }
        let total = hours * minutesPerHour + minutes
        return .seconds(Double(negative ? -total : total) * secondsPerMinute)
    }
}

extension String {
    fileprivate func leftPadded(to length: Int) -> String {
        String(repeating: "0", count: Swift.max(0, length - count)) + self
    }
}
