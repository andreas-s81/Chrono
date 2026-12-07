import ChronoCore
import Foundation

/// The editor's one date and two times (spec tracker D14b): the date moves the whole entry; the end is a time of day
/// after the start, the next day when it reads earlier.
extension EntryEditorViewModel {
    /// Up to this long, the end is a time alone; a longer entry shows the end's date as well.
    static let longestTimeOnlySpan = Duration.hours(24)

    /// The day the entry starts on. Setting it moves the start, and with the times editable the end and the pauses,
    /// by whole days, keeping their times of day.
    public var day: Date {
        get { startedAt }
        set {
            let days = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: startedAt), to: calendar.startOfDay(for: newValue)
            ).day
            guard let days, days != 0 else { return }
            startedAt = shifted(startedAt, by: days)
            guard canEditTimes else { return }
            endedAt = shifted(endedAt, by: days)
            pauses = pauses.map { pause in
                var moved = pause
                moved.startedAt = shifted(pause.startedAt, by: days)
                moved.endedAt = shifted(pause.endedAt, by: days)
                return moved
            }
        }
    }

    /// The end as a time of day. Setting it puts the end at that time on the start's day, or on the next day when
    /// that isn't after the start: 22:00 to 01:00 runs over midnight.
    public var endTime: Date {
        get { endedAt }
        set {
            let clock = calendar.dateComponents([.hour, .minute, .second], from: newValue)
            guard
                let sameDay = calendar.date(
                    bySettingHour: clock.hour ?? 0, minute: clock.minute ?? 0, second: clock.second ?? 0,
                    of: startedAt)
            else { return }
            endedAt = sameDay > startedAt ? sameDay : shifted(sameDay, by: 1)
        }
    }

    /// Whether the end is shown as a time alone: an entry shorter than a day, ending after it starts.
    public var showsEndAsTime: Bool {
        endedAt > startedAt && Duration.between(startedAt, endedAt) < Self.longestTimeOnlySpan
    }

    /// Whether the end falls on a later day than the start, for the "+1 day" note.
    public var endsNextDay: Bool {
        !calendar.isDate(endedAt, inSameDayAs: startedAt) && endedAt > startedAt
    }

    private func shifted(_ date: Date, by days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }
}
