import ChronoCore
import ChronoDesign
import SwiftUI

/// Month view: a calendar of day figures; a day opens in Day view (spec timeline D19).
struct TimelineMonthGrid: View {
    private enum Layout {
        static let cellHeight: CGFloat = 78
        static let dot: CGFloat = 6
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    private var format: TimelineFormat { TimelineFormat(locale: locale, calendar: model.calendar) }

    /// Calendar rows of seven cells; the first starts with blanks and the last may end short.
    private func rows(_ days: [MonthDay], blanks: Int) -> [[MonthDay?]] {
        let cells: [MonthDay?] = Array(repeating: nil, count: blanks) + days
        return stride(from: 0, to: cells.count, by: Weekday.allCases.count).map {
            Array(cells[$0..<min($0 + Weekday.allCases.count, cells.count)])
        }
    }

    var body: some View {
        let days = model.monthDays
        let blanks = model.leadingBlanks
        ScrollView {
            // A month has few cells, so all are built (a lazy grid left rows out of the drawing).
            Grid(horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.sm) {
                GridRow {
                    ForEach(model.weekDays, id: \.self) { day in
                        Text(format.weekday(day))
                            .chronoFont(.label)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                }
                ForEach(Array(rows(days, blanks: blanks).enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(0..<Weekday.allCases.count, id: \.self) { column in
                            if column < row.count, let day = row[column] {
                                cell(day)
                            } else {
                                Color.clear.frame(height: Layout.cellHeight).accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func cell(_ day: MonthDay) -> some View {
        let tags = model.tags(of: day.tagIDs)
        let logged = day.logged > .zero ? format.hours(day.logged) : ""
        return Button {
            model.open(day: day.day)
        } label: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(format.dayNumber(day.day))
                        .chronoFont(.bodyEmphasis)
                        .foregroundStyle(day.day == model.today ? theme.colors.accentPrimary : theme.colors.textPrimary)
                    Spacer(minLength: 0)
                    if let kind = day.dayOff {
                        Image(systemName: DayOffStrings.symbol(kind))
                            .foregroundStyle(theme.colors.textSecondary)
                    } else if day.reachedTarget {
                        Image(systemName: TimelineSymbol.reached)
                            .foregroundStyle(theme.colors.statusSuccess)
                    }
                }
                Text(logged)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textPrimary)
                if let holiday = model.holidayName(on: day.day) {
                    Label(holiday, systemImage: TimelineSymbol.holiday)
                        .chronoFont(.micro)
                        .foregroundStyle(theme.colors.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                HStack(spacing: Spacing.xs) {
                    ForEach(tags) { ColorDot(colorHex: $0.colorHex, diameter: Layout.dot) }
                }
            }
            .padding(Spacing.md)
            .frame(
                maxWidth: .infinity, minHeight: Layout.cellHeight, maxHeight: Layout.cellHeight, alignment: .topLeading
            )
            .background(
                theme.colors.surfaceContainer, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken(day, tags: tags))
        .accessibilityIdentifier(TimelineAccessibilityID.monthDay)
    }

    private func spoken(_ day: MonthDay, tags: [ChronoCore.Tag]) -> String {
        var parts = [format.spokenDay(day.day), format.compact(day.logged)]
        if let kind = day.dayOff { parts.append(DayOffStrings.name(kind)) }
        if let holiday = model.holidayName(on: day.day) { parts.append(TimelineStrings.publicHoliday(holiday)) }
        if day.reachedTarget { parts.append(TimelineStrings.targetReached) }
        parts += tags.map(\.name)
        return parts.joined(separator: ", ")
    }
}
