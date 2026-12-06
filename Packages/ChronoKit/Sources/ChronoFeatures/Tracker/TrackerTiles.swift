import ChronoCore
import ChronoDesign
import SwiftUI

/// Logged Today, Focus Sessions and Daily Target (spec tracker D1–D4).
struct TrackerTiles: View {
    private enum Layout {
        /// The progress ring's diameter.
        static let footerHeight: CGFloat = 64
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let stats: DayStats

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Spacing.xl) { tiles }
            VStack(spacing: Spacing.xl) { tiles }
        }
    }

    @ViewBuilder private var tiles: some View {
        logged
        sessions
        target
    }

    private var logged: some View {
        let goal =
            stats.target > .zero
            ? TrackerViewStrings.ofTarget(stats.target.formatted(DurationFormat.hoursAndMinutes.locale(locale))) : nil
        return tile(
            TrackerViewStrings.loggedToday,
            value: stats.logged.formatted(DurationFormat.hoursMinutesClock.locale(locale)), trailing: goal
        ) {
            if let delta = stats.paceDelta {
                Label(pace, systemImage: delta < .zero ? TrackerSymbol.down : TrackerSymbol.up)
            } else {
                Text(pace)
            }
        }
    }

    private var pace: String {
        guard let delta = stats.paceDelta else { return TrackerViewStrings.noPace }
        let amount = (delta < .zero ? .zero - delta : delta).formatted(DurationFormat.compact.locale(locale))
        let sign = delta < .zero ? "−" : "+"
        return TrackerViewStrings.pace(sign + amount)
    }

    private var sessions: some View {
        let average = stats.averageSession.map {
            TrackerViewStrings.average($0.formatted(DurationFormat.compactMinutes.locale(locale)))
        }
        return tile(
            TrackerViewStrings.focusSessions, value: stats.sessionCount.formatted(.number.locale(locale)),
            trailing: TrackerViewStrings.completed
        ) {
            HStack(spacing: Spacing.lg) {
                SegmentedDashes(
                    filled: stats.dashes.filled, total: stats.dashes.total, label: TrackerViewStrings.focusSessions)
                if let average {
                    Text(average).chronoFont(.monoCaption)
                }
            }
        }
    }

    private var target: some View {
        let progress = stats.progress
        let goal = stats.target.formatted(DurationFormat.compact.locale(locale))
        let note = targetNote(goal: goal)
        return tile(
            TrackerViewStrings.dailyTarget,
            value: progress.map { Int(($0 * 100).rounded(.down)).formatted(.number.locale(locale)) }
                ?? TrackerViewStrings.noValue,
            trailing: progress == nil ? nil : TrackerViewStrings.percent
        ) {
            HStack(spacing: Spacing.lg) {
                Text(note)
                Spacer(minLength: Spacing.md)
                ProgressRing(
                    fraction: progress ?? 0, centerLabel: progress == nil ? "" : goal, diameter: .regular)
            }
        }
    }

    /// A `StatTile` with a footer of the ring's height, so the three line up. VoiceOver reads the tile's title and
    /// value, then the footer's own elements (the pace or average, the dashes or the ring): merging them into one
    /// element would hide the progress indicators and leave the contrast audit judging graphics as text.
    private func tile(
        _ title: String, value: String, trailing: String?, @ViewBuilder footer: () -> some View
    ) -> some View {
        StatTile(title: title, value: value, trailing: trailing) {
            footer()
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
                .frame(maxWidth: .infinity, minHeight: Layout.footerHeight, alignment: .leading)
        }
    }

    private func targetNote(goal: String) -> String {
        guard stats.progress != nil else { return ScheduleStrings.dayOff }
        let missing = stats.remaining
        let amount = (missing < .zero ? .zero - missing : missing).formatted(DurationFormat.compact.locale(locale))
        return missing > .zero
            ? TrackerViewStrings.remaining(amount, goal: goal) : TrackerViewStrings.past(amount, goal: goal)
    }
}
