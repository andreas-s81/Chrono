import Charts
import ChronoCore
import ChronoDesign
import SwiftUI

/// The right column: week figures, daily breakdown, days off, the default workday and the inspector (spec timeline
/// D15–D17, D25, D10).
struct TimelineSideColumn: View {
    let model: TimelineViewModel

    var body: some View {
        // The running session moves the figures; once a minute is as fine as they are shown.
        TimelineView(.everyMinute(while: model.controls.isRunning)) { _ in
            VStack(spacing: Spacing.lg) {
                TimelineMetricsCard(model: model, summary: model.summary)
                TimelineBreakdownCard(model: model)
                DaysOffCard(model: model.daysOff, year: model.selectedDay.year) { model.select(day: $0) }
                TimelineWorkdayCard(model: model)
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
        let size = format.hours(isUp ? change : .zero - change)
        let amount = isUp ? TimelineStrings.increase(size) : TimelineStrings.decrease(size)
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
            ProgressView(value: summary.filledFraction) { Text(SharedStrings.weeklyTarget) }
                .accessibilityLabel(SharedStrings.weeklyTarget)
                .accessibilityValue(SharedStrings.ratio(format.hours(summary.logged), format.hours(summary.target)))
        }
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
                    DayOffMenu(model: model)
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
        let kind = model.dayOff(on: day)
        let logged = format.hours(model.logged(on: day))
        let ratio = SharedStrings.ratio(logged, format.hours(model.target(on: day)))
        // A day that expects nothing shows only what was logged, with the kind beside it (spec schedule D30).
        let shown = kind.map { DayOffStrings.marked($0.zeroesTarget ? logged : ratio, kind: $0) } ?? ratio
        let figures = shown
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
        .disabled(!model.canAdjustTarget(on: day))
    }
}

private struct TimelineWorkdayCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    var body: some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(TimelineStrings.defaultWorkday)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Button {
                    Task { await model.logDefaultWorkday() }
                } label: {
                    Text(TimelineStrings.logDefaultWorkday)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                .disabled(!model.canLogDefaultWorkday)
                .accessibilityIdentifier(TimelineAccessibilityID.logWorkday)
                detail(format)
            }
        }
    }

    /// What it would log, or why it can't.
    @ViewBuilder private func detail(_ format: TimelineFormat) -> some View {
        switch model.defaultWorkday {
        case .success(let plan):
            Text(
                TimelineStrings.workdayDetail(
                    format.range(plan.span.start, plan.span.end), format.hours(plan.activeDuration))
            )
            .chronoFont(.caption)
            .foregroundStyle(theme.colors.textSecondary)
            .accessibilityIdentifier(TimelineAccessibilityID.workdayReason)
        case .failure(let refusal):
            Text(TimelineStrings.workdayUnavailable(refusal))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
                .accessibilityIdentifier(TimelineAccessibilityID.workdayReason)
        }
    }
}

/// "Day Off" on the selected day: Mark as ▸ Vacation / Sick day / Time off in lieu, and Remove Day Off (spec schedule D30).
private struct DayOffMenu: View {
    let model: TimelineViewModel

    var body: some View {
        let day = model.selectedDay
        Menu(ScheduleStrings.dayOff, systemImage: DayOffStrings.symbol(model.dayOff(on: day) ?? .vacation)) {
            Menu(TimelineStrings.markAs) {
                ForEach(DayOffKind.allCases, id: \.self) { kind in
                    Button(DayOffStrings.name(kind), systemImage: DayOffStrings.symbol(kind)) {
                        Task { await model.markDayOff(kind, on: day) }
                    }
                    .accessibilityIdentifier(TimelineAccessibilityID.dayOffMark(kind))
                }
            }
            Button(TimelineStrings.removeDayOff) { Task { await model.removeDayOff(on: day) } }
                .disabled(model.dayOff(on: day) == nil)
                .accessibilityIdentifier(TimelineAccessibilityID.dayOffRemove)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(!model.canMarkDayOff(on: day))
        .accessibilityIdentifier(TimelineAccessibilityID.dayOffMenu)
    }
}
