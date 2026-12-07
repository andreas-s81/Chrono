import ChronoCore
import ChronoDesign
import SwiftUI

/// The all-day row between the column headers and the hour grid (spec timeline D23), as calendars show all-day
/// events: a day off and a public holiday each get a chip across the day's column. Shown only when a day in view has
/// one.
struct TimelineAllDayRow: View {
    @Environment(\.chronoTheme) private var theme
    let model: TimelineViewModel
    let columns: [TimelineColumn]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Text(TimelineStrings.allDay)
                .chronoFont(.micro)
                .foregroundStyle(theme.colors.textSecondary)
                .frame(width: GridLayout.gutter)
                .accessibilityHidden(true)
            ForEach(columns) { column in
                switch column {
                case .day(let day, _):
                    VStack(spacing: Spacing.xxs) {
                        ForEach(model.allDayItems(on: day)) { AllDayChip(item: $0) }
                    }
                    .padding(.horizontal, Spacing.xxs)
                    .frame(maxWidth: .infinity, alignment: .top)
                case .folded:
                    Color.clear.frame(width: GridLayout.foldedWidth, height: 0)
                }
            }
        }
        .padding(.bottom, Spacing.sm)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(TimelineAccessibilityID.allDay)
    }
}

/// One all-day item: a symbol and a name on a tinted chip.
private struct AllDayChip: View {
    @Environment(\.chronoTheme) private var theme
    let item: AllDayItem

    var body: some View {
        Label(text, systemImage: symbol)
            .chronoFont(.caption)
            .lineLimit(1)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(BlockSurface(color: color, emphasis: .regular))
            .help(spoken)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(spoken)
    }

    private var text: String {
        switch item {
        case .dayOff(let kind, _): DayOffStrings.chip(kind)
        case .holiday(let name, _): name
        }
    }

    private var spoken: String {
        switch item {
        case .dayOff(let kind, _): DayOffStrings.name(kind)
        case .holiday(let name, _): TimelineStrings.publicHoliday(name)
        }
    }

    private var symbol: String {
        switch item {
        case .dayOff(let kind, _): DayOffStrings.symbol(kind)
        case .holiday: TimelineSymbol.holiday
        }
    }

    private var color: RGBA {
        switch item {
        case .dayOff: theme.colors.rgba.accentTertiary
        case .holiday: theme.colors.rgba.accentSecondary
        }
    }
}
