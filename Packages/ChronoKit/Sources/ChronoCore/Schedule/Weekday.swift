import Foundation

/// A day of the week, numbered as `Calendar.component(.weekday, …)` returns it. Stored by name, so the saved
/// settings read as words.
public enum Weekday: Int, Sendable, CaseIterable, Codable {
    case sunday = 1
    case monday, tuesday, wednesday, thursday, friday, saturday

    private var storedName: String { String(describing: self) }

    public init(from decoder: any Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        guard let day = Weekday.allCases.first(where: { $0.storedName == name }) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "unknown weekday \(name)"))
        }
        self = day
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storedName)
    }

    /// The weekday of `date` in `calendar`.
    public init?(of date: Date, calendar: Calendar) {
        self.init(rawValue: calendar.component(.weekday, from: date))
    }

    /// The seven days starting with the calendar's first weekday (NFR MN6).
    public static func ordered(firstWeekday: Int) -> [Weekday] {
        let all = Weekday.allCases
        let start = all.firstIndex { $0.rawValue == firstWeekday } ?? all.startIndex
        return Array(all[start...] + all[..<start])
    }
}
