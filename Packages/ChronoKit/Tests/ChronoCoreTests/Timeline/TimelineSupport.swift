import ChronoCore
import Foundation

/// A time in Berlin in December 2026, whose 7th is a Monday.
func dec(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    berlin.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .distantPast
}

func decDay(_ day: Int) -> DayKey { DayKey(year: 2026, month: 12, day: day) }

func timelineEntry(
    _ title: String, _ start: Date, _ end: Date, tags: [Tag.ID] = [], pauses: [Pause] = []
) -> TimeEntry {
    ManualEntry.entry(title: title, startedAt: start, endedAt: end, tagIDs: tags, notes: nil, pauses: pauses)
}
