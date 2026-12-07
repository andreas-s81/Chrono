import Foundation

/// A local calendar day, independent of time zone: the key for overrides and holidays. Written `yyyy-MM-dd`.
public struct DayKey: Hashable, Sendable, Comparable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day `date` falls on in `calendar`'s time zone, counted in the Gregorian calendar.
    public init(_ date: Date, calendar: Calendar) {
        let parts = Self.counting(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    /// Parses `yyyy-MM-dd`; `nil` for anything else, including a day that doesn't exist.
    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard text.count == Self.textLength, parts.count == 3,
            parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
            parts[0].count == 4, parts[1].count == 2,
            let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        let candidate = DayKey(year: year, month: month, day: day)
        guard let date = candidate.noon(in: Self.utc), DayKey(date, calendar: Self.utc) == candidate else { return nil }
        self = candidate
    }

    /// UTC, where day arithmetic has no daylight-saving gaps. Built once: the day loops call it per day.
    private static let utc = gregorian(.gmt)
    private static let textLength = 10
    private static let noonHour = 12

    /// Noon on this day, a time every day has whatever the daylight-saving rules do.
    public func noon(in calendar: Calendar) -> Date? {
        Self.counting(in: calendar.timeZone)
            .date(from: DateComponents(year: year, month: month, day: day, hour: Self.noonHour))
    }

    /// The day `days` after this one (before, when negative).
    public func adding(days: Int) -> DayKey? {
        guard let date = noon(in: Self.utc), let moved = Self.utc.date(byAdding: .day, value: days, to: date) else {
            return nil
        }
        return DayKey(moved, calendar: Self.utc)
    }

    /// The weekday this day falls on.
    public var weekday: Weekday? {
        noon(in: Self.utc).flatMap { Weekday(of: $0, calendar: Self.utc) }
    }

    public var description: String {
        "\(Self.padded(year, 4))-\(Self.padded(month, 2))-\(Self.padded(day, 2))"
    }

    private static func padded(_ value: Int, _ width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let key = DayKey(text) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "not a yyyy-MM-dd day: \(text)"))
        }
        self = key
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    /// `gregorian(timeZone)`, reusing the UTC one that day arithmetic asks for.
    private static func counting(in timeZone: TimeZone) -> Calendar {
        timeZone == utc.timeZone ? utc : gregorian(timeZone)
    }

    /// The Gregorian calendar in `timeZone`: what a `DayKey` counts in.
    static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

extension ClosedRange<DayKey> {
    /// Every day of the range, first to last.
    public var days: [DayKey] {
        var result: [DayKey] = []
        var day: DayKey? = lowerBound
        while let current = day, current <= upperBound {
            result.append(current)
            day = current.adding(days: 1)
        }
        return result
    }
}
