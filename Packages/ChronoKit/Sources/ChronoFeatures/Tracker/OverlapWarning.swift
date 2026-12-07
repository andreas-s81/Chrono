import ChronoCore
import ChronoDesign
import SwiftUI

/// Warns that a session runs over committed entries, which logging it will cut or remove (timeline D7), and names
/// the earliest of them. Shows nothing when there are none.
struct OverlapWarning: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let overlapping: [TimeEntry]
    let calendar: Calendar
    let accessibilityID: String

    var body: some View {
        if !overlapping.isEmpty {
            Text(TrackerViewStrings.overlapWarning(overlapping.count))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityIdentifier(accessibilityID)
            if let first = overlapping.min(by: { $0.startedAt < $1.startedAt }) {
                Text(TrackerViewStrings.overlapFirst(first, locale: locale, calendar: calendar))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusWarning)
            }
        }
    }
}
