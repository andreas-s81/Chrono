import Foundation

/// The file name of a snapshot: `chrono-<UTC yyyyMMdd-HHmmss>-<kind>.sqlite` (spec data-portability D2).
/// Anything else in the folder is not a snapshot and is ignored.
public enum SnapshotName {
    public static let fileExtension = "sqlite"
    private static let prefix = "chrono-"
    private static let utc = TimeZone(identifier: "UTC") ?? .gmt
    private static let separator: Character = "-"
    private static let digitCounts = (date: 8, time: 6)

    /// The file name for a snapshot of `kind` made at `date`, to the second.
    public static func make(kind: SnapshotKind, at date: Date) -> String {
        "\(prefix)\(stamp(date))\(separator)\(kind.rawValue).\(fileExtension)"
    }

    /// `yyyyMMdd-HHmmss` in UTC: the part of a name that says when.
    public static func stamp(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let day = digits(parts.year, 4) + digits(parts.month, 2) + digits(parts.day, 2)
        let time = digits(parts.hour, 2) + digits(parts.minute, 2) + digits(parts.second, 2)
        return "\(day)\(separator)\(time)"
    }

    /// The date and kind a file name stands for, or `nil` when it isn't exactly a snapshot name.
    public static func parse(_ name: String) -> (date: Date, kind: SnapshotKind)? {
        guard name.hasPrefix(prefix), name.hasSuffix(".\(fileExtension)") else { return nil }
        let stem = name.dropFirst(prefix.count).dropLast(fileExtension.count + 1)
        let fields = stem.split(separator: separator, omittingEmptySubsequences: false)
        guard fields.count == 3, let kind = SnapshotKind(rawValue: String(fields[2])) else { return nil }
        let day = String(fields[0])
        let time = String(fields[1])
        guard day.count == digitCounts.date, time.count == digitCounts.time,
            let dayValue = Int(day), let timeValue = Int(time), day.allSatisfy(\.isASCII), time.allSatisfy(\.isASCII)
        else { return nil }
        var parts = DateComponents()
        parts.year = dayValue / 10_000
        parts.month = dayValue / 100 % 100
        parts.day = dayValue % 100
        parts.hour = timeValue / 10_000
        parts.minute = timeValue / 100 % 100
        parts.second = timeValue % 100
        guard let date = calendar.date(from: parts), make(kind: kind, at: date) == name else { return nil }
        return (date, kind)
    }

    /// The hidden name a snapshot is written under until it is verified: `.<name>.partial`.
    public static func partial(_ name: String) -> String {
        "\(partialPrefix)\(name)\(partialSuffix)"
    }

    /// Whether `name` is the hidden name of an unfinished snapshot, and nothing else.
    public static func isPartial(_ name: String) -> Bool {
        guard name.hasPrefix(partialPrefix), name.hasSuffix(partialSuffix) else { return false }
        let inner = String(name.dropFirst(partialPrefix.count).dropLast(partialSuffix.count))
        return parse(inner) != nil
    }

    private static let partialPrefix = "."
    private static let partialSuffix = ".partial"

    /// The Gregorian calendar in UTC: snapshot names and retention ages are counted in it.
    public static var utcCalendar: Calendar { calendar }

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar
    }

    private static func digits(_ value: Int?, _ width: Int) -> String {
        let text = String(value ?? 0)
        return String(repeating: "0", count: max(0, width - text.count)) + text
    }
}
