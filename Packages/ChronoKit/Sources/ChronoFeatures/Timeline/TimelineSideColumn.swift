import Charts
import ChronoCore
import ChronoDesign
import SwiftUI

/// The right column: week figures, daily breakdown, quick presets and the inspector (spec timeline D15–D17, D10).
struct TimelineSideColumn: View {
    let model: TimelineViewModel

    var body: some View {
        // The running session moves the figures; once a minute is as fine as they are shown.
        TimelineView(.everyMinute) { _ in
            VStack(spacing: Spacing.lg) {
                TimelineMetricsCard(model: model, summary: model.summary)
                TimelineBreakdownCard(model: model)
                TimelinePresetsCard(model: model)
                TimelineInspector(model: model)
                    .id(TimelineAccessibilityID.inspector)
            }
        }
    }
}

private struct TimelineMetricsCard: View {
    private enum Layout {
        static let barHeight: CGFloat = 8
        static let chartHeight: CGFloat = 44
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let summary: WeekSummary

    private var format: TimelineFormat { TimelineFormat(locale: locale, calendar: model.calendar) }

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(TimelineStrings.weeklyMetrics)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                figures
                if let change = summary.change { changeLine(change) }
                bar
                chart
                if let average = summary.average {
                    Text(TimelineStrings.averagePerDay(format.hours(average)))
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
            }
        }
    }

    private var figures: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(format.hours(summary.logged))
                .chronoFont(.metric)
            if summary.target > .zero {
                Text(SharedStrings.of(format.hours(summary.target)))
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func changeLine(_ change: Duration) -> some View {
        let isUp = change >= .zero
        let sign = isUp ? "+" : "−"
        let amount = sign + format.hours(isUp ? change : .zero - change)
        return Label(
            TimelineStrings.versusLastWeek(amount),
            systemImage: isUp ? TimelineSymbol.changeUp : TimelineSymbol.changeDown
        )
        .chronoFont(.caption)
        .foregroundStyle(theme.colors.textSecondary)
    }

    private var bar: some View {
        let segments = model.barSegments(of: summary)
        return GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(segments) { segment in
                    Color(BlockSurface.color(tagHex: segment.tag?.colorHex, in: theme))
                        .frame(width: proxy.size.width * segment.width)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: Layout.barHeight)
        .background(theme.colors.surfaceHigh)
        .clipShape(Capsule())
        // A progress indicator, so it has a role as well as a name and value.
        .accessibilityRepresentation {
            ProgressView(value: fraction) { Text(SharedStrings.weeklyTarget) }
                .accessibilityLabel(SharedStrings.weeklyTarget)
                .accessibilityValue(SharedStrings.ratio(format.hours(summary.logged), format.hours(summary.target)))
        }
    }

    /// The share of the weekly target logged, 0 to 1.
    private var fraction: Double {
        summary.target > .zero ? min(max(summary.logged / summary.target, 0), 1) : 0
    }

    private var chart: some View {
        Chart(summary.days, id: \.self) { day in
            LineMark(
                x: .value(TimelineStrings.scope(.day), format.weekday(day)),
                y: .value(TimelineStrings.hoursPerDay, (summary.perDay[day] ?? .zero) / .hours(1))
            )
            .foregroundStyle(theme.colors.accentPrimary)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: Layout.chartHeight)
        // One element that says every day, with a role: the chart's own per-mark elements have none.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TimelineStrings.hoursPerDay)
        .accessibilityValue(spokenDays)
        .accessibilityAddTraits(.isImage)
    }

    private var spokenDays: String {
        summary.days.map {
            TimelineStrings.spokenDayHours(format.spokenDay($0), format.hours(summary.perDay[$0] ?? .zero))
        }
        .formatted(.list(type: .and, width: .narrow).locale(format.locale))
    }
}

private struct TimelineBreakdownCard: View {
    @Environment(\.chronoTheme) private var theme
    let model: TimelineViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text(TimelineStrings.dailyBreakdown)
                        .chronoFont(.label)
                        .foregroundStyle(theme.colors.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    ShortcutHint(keys: TimelineStrings.adjustKeys, label: TimelineStrings.adjust)
                }
                ForEach(model.breakdownDays, id: \.self) { day in
                    TimelineBreakdownRow(model: model, day: day)
                }
            }
        }
    }
}

private struct TimelineBreakdownRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let day: DayKey

    var body: some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        let name = [format.weekday(day), format.dayNumber(day)].joined(separator: " ")
        let figures = SharedStrings.ratio(format.hours(model.logged(on: day)), format.hours(model.target(on: day)))
        let isSelected = day == model.selectedDay
        HStack(spacing: Spacing.sm) {
            Button {
                model.select(day: day)
            } label: {
                HStack {
                    Text(name).chronoFont(.caption)
                    Spacer(minLength: Spacing.sm)
                    Text(figures).chronoFont(.monoCaption)
                }
                .foregroundStyle(isSelected ? theme.colors.accentPrimary : theme.colors.textPrimary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel([format.spokenDay(day), figures].joined(separator: ", "))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            adjuster(TimelineStrings.lowerTarget(name), TimelineSymbol.lower, steps: -1)
            adjuster(TimelineStrings.raiseTarget(name), TimelineSymbol.raise, steps: 1)
            Button(TimelineStrings.resetTarget(name), systemImage: TimelineSymbol.reset) {
                Task { await model.resetTarget(on: day) }
            }
            .buttonStyle(.chronoIcon(size: .compact))
            // Keeps its place, so the other buttons don't move once a day is changed.
            .opacity(model.isOverridden(day) ? 1 : 0)
            .disabled(!model.isOverridden(day))
            .accessibilityHidden(!model.isOverridden(day))
        }
    }

    private func adjuster(_ label: String, _ symbol: String, steps: Int) -> some View {
        Button(label, systemImage: symbol) {
            Task { await model.adjustTarget(on: day, by: steps) }
        }
        .buttonStyle(.chronoIcon(size: .compact))
    }
}

private struct TimelinePresetsCard: View {
    private enum Layout {
        static let columns = 2
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    var body: some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(SharedStrings.quickPresets)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                // A `Grid` and not a `LazyVGrid`: a lazy one builds nothing below the visible part of the scroll view,
                // so the presets would not exist for VoiceOver or a UI test until scrolled to.
                Grid(horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.sm) {
                    ForEach(Array(stride(from: 0, to: QuickPreset.all.count, by: Layout.columns)), id: \.self) {
                        start in
                        GridRow {
                            ForEach(start..<min(start + Layout.columns, QuickPreset.all.count), id: \.self) { index in
                                presetButton(index, format: format)
                            }
                        }
                    }
                }
            }
        }
    }

    private func presetButton(_ index: Int, format: TimelineFormat) -> some View {
        let preset = QuickPreset.all[index]
        return Button {
            Task { await model.apply(preset) }
        } label: {
            Text(TimelineStrings.preset(format.compact(preset.length), preset.title))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        .disabled(!model.canAddEntry)
        .accessibilityIdentifier(TimelineAccessibilityID.preset(index))
    }
}
