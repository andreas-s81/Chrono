import Foundation

extension ExportEncoder {
    private static let lineBreak = "\r\n"

    /// RFC 4180: a header row, one row per entry, CRLF after every row. Values are written as they are, with no
    /// spreadsheet-formula escaping (spec D9).
    public static func csv(_ input: ExportInput, options: ExportOptions) -> String {
        var header = ["id", "title", "date", "started_at", "ended_at", "active_seconds"]
        if options.includeTags { header.append("tags") }
        if options.includeNotes { header.append("notes") }
        if options.includePauses { header.append("break_seconds") }
        let names = Dictionary(uniqueKeysWithValues: input.tags.map { ($0.id, $0.name) })
        let rows = input.entries.map { entry -> [String] in
            var row = [
                entry.id.uuidString, entry.title, DayKey(entry.startedAt, calendar: input.calendar).description,
                entry.startedAt.formatted(.iso8601), entry.endedAt.formatted(.iso8601),
                String(seconds(entry.activeDuration)),
            ]
            if options.includeTags { row.append(entry.tagIDs.compactMap { names[$0] }.joined(separator: ";")) }
            if options.includeNotes { row.append(entry.notes ?? "") }
            if options.includePauses { row.append(String(seconds(entry.pauses.reduce(.zero) { $0 + $1.duration }))) }
            return row
        }
        return ([header] + rows).map { $0.map(field).joined(separator: ",") + lineBreak }.joined()
    }

    private static func field(_ value: String) -> String {
        // Scalars, not Characters: "\r\n" is one Character, so a lone "\n" or "\r" would not match it.
        guard value.unicodeScalars.contains(where: { ",\"\r\n".unicodeScalars.contains($0) }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// `6h 30m` whatever the Mac's language, like the weekdays and clock times (spec D10): the file reads the same
    /// everywhere.
    private static let fileLocale = Locale(identifier: "en_US_POSIX")
    private static let duration = DurationFormat.hoursAndMinutes.locale(fileLocale)

    /// A section per day with entries, oldest first (spec D10). Times are local.
    public static func markdown(_ input: ExportInput, options: ExportOptions) -> String {
        var calendar = input.calendar
        calendar.locale = fileLocale
        let names = Dictionary(uniqueKeysWithValues: input.tags.map { ($0.id, $0.name) })
        let days = Dictionary(grouping: input.entries) { DayKey($0.startedAt, calendar: calendar) }
        var lines = ["# Chrono time entries", ""]
        if days.isEmpty { lines.append("No entries in this range.") }
        for day in days.keys.sorted() {
            let entries = days[day] ?? []
            let total = entries.reduce(Duration.zero) { $0 + $1.activeDuration }
            let weekday =
                day.noon(in: calendar).map { calendar.shortWeekdaySymbols[calendar.component(.weekday, from: $0) - 1] }
                ?? ""
            lines.append("## \(day) · \(weekday) · \(total.formatted(Self.duration))")
            lines.append("")
            for entry in entries { lines += entryLines(entry, names: names, calendar: calendar, options: options) }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private static func entryLines(
        _ entry: TimeEntry, names: [Tag.ID: String], calendar: Calendar, options: ExportOptions
    ) -> [String] {
        let title = entry.title.isEmpty ? "Untitled" : entry.title
        var line =
            "- \(clock(entry.startedAt, calendar))–\(clock(entry.endedAt, calendar)) \(title) (\(entry.activeDuration.formatted(Self.duration)))"
        if options.includeTags {
            line += entry.tagIDs.compactMap { names[$0] }.map { " #\($0)" }.joined()
        }
        var lines: [String]
        if options.includeNotes, let notes = entry.notes, !notes.isEmpty {
            let parts = notes.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            line += " — \(parts[0])"
            lines = [line] + parts.dropFirst().map { "  \($0)" }
        } else {
            lines = [line]
        }
        if options.includePauses {
            for pause in entry.pauses {
                lines.append(
                    "  - paused \(clock(pause.startedAt, calendar))–\(clock(pause.endedAt, calendar)) (\(pause.kind.rawValue))"
                )
            }
        }
        return lines
    }

    /// `09:05`: always two digits, 24 hours, in the calendar's time zone.
    private static func clock(_ date: Date, _ calendar: Calendar) -> String {
        let style = Date.FormatStyle(
            locale: fileLocale, calendar: calendar, timeZone: calendar.timeZone)
        return date.formatted(style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }
}
