import ChronoCore
import ChronoDesign
import SwiftUI

/// The core work window (spec schedule D5) in the Workweek Schedule dialog: two pickers in quarter hours over a
/// 24-hour bar.
struct CoreWindowSection: View {
    private enum Layout {
        static let barHeight: CGFloat = 12
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Binding var window: CoreWindow
    let calendar: Calendar

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            SettingRow(title: ScheduleStrings.coreWindowTitle, detail: ScheduleStrings.coreWindowSubtitle) {
                picker(ScheduleStrings.coreStart, selection: $window.start)
                    .accessibilityIdentifier(ScheduleAccessibilityID.coreStart)
                picker(ScheduleStrings.coreEnd, selection: $window.end)
                    .accessibilityIdentifier(ScheduleAccessibilityID.coreEnd)
            }
            bar
        }
    }

    private func picker(_ title: String, selection: Binding<TimeOfDay>) -> some View {
        Picker(title, selection: selection) {
            ForEach(
                Array(stride(from: 0, to: ScheduleLimits.minutesPerDay, by: ScheduleLimits.timeStepMinutes)), id: \.self
            ) { minutes in
                Text(text(TimeOfDay(minutes: minutes))).tag(TimeOfDay(minutes: minutes))
            }
        }
        .fixedSize()
    }

    private var bar: some View {
        VStack(spacing: Spacing.xs) {
            GeometryReader { geometry in
                let day = CGFloat(ScheduleLimits.minutesPerDay)
                let start = geometry.size.width * CGFloat(window.start.minutes) / day
                let end = geometry.size.width * CGFloat(window.end.minutes) / day
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.colors.surfaceHigh)
                    Capsule()
                        .fill(theme.colors.accentPrimary)
                        .frame(width: max(end - start, 0))
                        .offset(x: start)
                }
            }
            .frame(height: Layout.barHeight)
            HStack {
                Text(text(TimeOfDay(minutes: 0)))
                Spacer(minLength: Spacing.md)
                Text(ScheduleStrings.coreIn(text(window.start)))
                Spacer(minLength: Spacing.md)
                Text(ScheduleStrings.coreOut(text(window.end)))
            }
            .chronoFont(.monoCaption)
            .foregroundStyle(theme.colors.textSecondary)
        }
        .accessibilityHidden(true)
    }

    /// The time in the user's 12 or 24 hour style (NFR MN6).
    private func text(_ time: TimeOfDay) -> String {
        TimeOfDayFormat.text(time, calendar: calendar, locale: locale)
    }
}
