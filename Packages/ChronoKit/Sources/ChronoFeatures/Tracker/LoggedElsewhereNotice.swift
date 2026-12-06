import ChronoCore
import ChronoDesign
import SwiftUI

/// Says where an entry went that was just logged but starts on another day than today (tracker D1), because it
/// would otherwise vanish from the screen without a word.
struct LoggedElsewhereNotice: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TrackerViewModel

    var body: some View {
        if let entry = model.loggedElsewhere {
            HStack(spacing: Spacing.lg) {
                Text(message(entry))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier(TrackerAccessibilityID.loggedElsewhere)
                Button(SharedStrings.ok) { model.controls.lastLogged = nil }
                    .accessibilityIdentifier(TrackerAccessibilityID.loggedElsewhereDismiss)
            }
            .padding(Spacing.lg)
            .background(theme.colors.surfaceContainer, in: RoundedRectangle(cornerRadius: Radius.lg))
        }
    }

    private func message(_ entry: TimeEntry) -> String {
        TrackerViewStrings.loggedElsewhere(
            TrackerViewStrings.day(of: entry, locale: locale, calendar: model.calendar),
            TrackerViewStrings.entryTimes(entry, locale: locale, calendar: model.calendar),
            entry.activeDuration.formatted(DurationFormat.compact.locale(locale)))
    }
}

extension TrackerViewStrings {
    /// The abbreviated day an entry starts on, in the calendar's own time zone, as the tracker's day test uses.
    static func day(of entry: TimeEntry, locale: Locale, calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)
        style.timeZone = calendar.timeZone
        return entry.startedAt.formatted(style)
    }

    /// "17:36 – 20:00" in the calendar's time zone.
    static func entryTimes(_ entry: TimeEntry, locale: Locale, calendar: Calendar) -> String {
        var time = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        time.timeZone = calendar.timeZone
        return range(entry.startedAt.formatted(time), entry.endedAt.formatted(time))
    }

    /// Which entry a warning means, with its day.
    static func overlapFirst(_ entry: TimeEntry, locale: Locale, calendar: Calendar) -> String {
        overlapFirst(
            entry.title.isEmpty ? untitled : entry.title,
            day: day(of: entry, locale: locale, calendar: calendar),
            times: entryTimes(entry, locale: locale, calendar: calendar))
    }
}
