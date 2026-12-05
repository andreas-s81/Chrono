import ChronoCore
import Foundation

/// Swift Testing also declares `Tag`; the tag tests mean Chrono's.
typealias Tag = ChronoCore.Tag

/// A fixed Berlin calendar with Monday-first weeks, so tests never depend on the Mac's settings.
let testCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
    calendar.firstWeekday = 2
    return calendar
}()

/// Saturday 2026-12-05 10:00 in Berlin; its week runs Monday 2026-11-30 to Monday 2026-12-07.
let saturday = Date(timeIntervalSince1970: 1_796_461_200)

/// `hours` after `saturday` (negative for earlier).
func atHours(_ hours: Double) -> Date { saturday.addingTimeInterval(hours * 3_600) }

/// An entry starting at `start`, fully active for `minutes`.
func entry(_ start: Date, minutes: Int, tags: [Tag]) -> TimeEntry {
    TimeEntry(
        title: "Work", startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60),
        activeDuration: .minutes(minutes), tagIDs: tags.map(\.id))
}

/// A tag with the given name, order and optional target.
func tag(
    _ name: String, order: Int, target: Duration? = nil, code: String? = nil, kind: String? = nil,
    color: String = "#ff6b35", archived: Bool = false
) -> Tag {
    Tag(
        name: name, colorHex: color, sortOrder: order, isArchived: archived, shortCode: code, kind: kind,
        weeklyTarget: target)
}
