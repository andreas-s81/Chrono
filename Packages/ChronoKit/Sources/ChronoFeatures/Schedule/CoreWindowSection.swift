import ChronoCore
import ChronoDesign
import SwiftUI

/// The core focus window (spec schedule D5): a chip opening two pickers in quarter hours, over a 24-hour bar.
struct CoreWindowSection: View {
    private enum Layout {
        static let barHeight: CGFloat = 12
        static let pickerWidth: CGFloat = 200
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Binding var window: CoreWindow
    let calendar: Calendar
    @State private var isEditing = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ScheduleRow(title: ScheduleStrings.coreWindowTitle, detail: ScheduleStrings.coreWindowSubtitle) {
                Button(ScheduleStrings.timeRange(text(window.start), text(window.end))) { isEditing = true }
                    .buttonStyle(ChronoButtonStyle(.secondary))
                    .accessibilityIdentifier(ScheduleAccessibilityID.coreWindow)
                    .popover(isPresented: $isEditing) { pickers }
            }
            bar
        }
    }

    private var pickers: some View {
        Form {
            picker(ScheduleStrings.coreStart, selection: $window.start)
            picker(ScheduleStrings.coreEnd, selection: $window.end)
        }
        .frame(width: Layout.pickerWidth)
        .padding(Spacing.xl)
    }

    private func picker(_ title: String, selection: Binding<TimeOfDay>) -> some View {
        Picker(title, selection: selection) {
            ForEach(
                Array(stride(from: 0, to: ScheduleLimits.minutesPerDay, by: ScheduleLimits.timeStepMinutes)), id: \.self
            ) { minutes in
                Text(text(TimeOfDay(minutes: minutes))).tag(TimeOfDay(minutes: minutes))
            }
        }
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
        let components = DateComponents(year: 2000, month: 1, day: 1, hour: time.hour, minute: time.minute)
        guard let date = calendar.date(from: components) else { return "" }
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}
