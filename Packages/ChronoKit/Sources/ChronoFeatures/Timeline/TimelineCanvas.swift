import ChronoCore
import ChronoDesign
import SwiftUI

/// The sizes of the day and week grid.
enum GridLayout {
    static let gutter: CGFloat = 56
    static let foldedWidth: CGFloat = 44
    static let hourHeightAtSixty: CGFloat = 60
    static let minimumBlock: CGFloat = 18
    static let laneGap: CGFloat = 2
    static let nowDot: CGFloat = 6
    static let dragDistance: CGFloat = 4

    /// A slot is as tall whatever it stands for, so a finer step gives a taller day (D4).
    static func hourHeight(zoomStep: Int) -> CGFloat {
        hourHeightAtSixty * CGFloat(Duration.hours(1) / Duration.minutes(zoomStep))
    }
}

/// A drag in progress, in hours of one day.
struct GridDrag: Equatable {
    let day: DayKey
    let from: Double
    let to: Double
}

/// Day and week view: column headers over a scrolling 24 hour grid (spec timeline D3–D5, D8).
struct TimelineCanvas: View {
    @Environment(\.chronoTheme) private var theme
    let model: TimelineViewModel

    var body: some View {
        // By the minute, for the now line and the running block's height; still when neither is shown.
        TimelineView(.everyMinute(while: model.movesWithTime)) { _ in grid(model.columns) }
            .background(theme.colors.surfaceBase)
            .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
                    .strokeBorder(theme.colors.borderSubtle, lineWidth: 1))
    }

    private func grid(_ columns: [TimelineColumn]) -> some View {
        VStack(spacing: 0) {
            TimelineColumnHeaders(model: model, columns: columns)
            if model.hasAllDayItems {
                TimelineAllDayRow(model: model, columns: columns)
            }
            Divider()
            TimelineScroller(model: model, columns: columns)
        }
    }
}

/// The scrolling grid, opened at the morning (D3) and moved again when the data arrives or the grid size changes.
private struct TimelineScroller: View {
    let model: TimelineViewModel
    let columns: [TimelineColumn]
    @State private var position: ScrollPosition
    @State private var visible = CGRect.zero

    init(model: TimelineViewModel, columns: [TimelineColumn]) {
        self.model = model
        self.columns = columns
        _position = State(initialValue: ScrollPosition(y: Self.offset(model, columns)))
    }

    private static func offset(_ model: TimelineViewModel, _ columns: [TimelineColumn]) -> CGFloat {
        CGFloat(model.openingHour(of: columns)) * GridLayout.hourHeight(zoomStep: model.zoomStep)
    }

    var body: some View {
        ScrollView {
            TimelineGridBody(model: model, columns: columns)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGRect.self) {
            $0.visibleRect
        } action: { _, new in
            visible = new
        }
        .onChange(of: model.isLoaded) { position.scrollTo(y: Self.offset(model, columns)) }
        .onChange(of: model.zoomStep) { position.scrollTo(y: Self.offset(model, columns)) }
        .onChange(of: model.selection) { revealSelection() }
    }

    /// A block chosen out of sight (a preset at the current time, say) is brought into view, an hour of context above.
    private func revealSelection() {
        let hourHeight = GridLayout.hourHeight(zoomStep: model.zoomStep)
        guard let block = columns.flatMap(\.blocks).first(where: { $0.row.id == model.selection }) else { return }
        let top = CGFloat(block.startHour) * hourHeight
        let bottom = CGFloat(block.endHour) * hourHeight
        guard top < visible.minY || bottom > visible.maxY else { return }
        position.scrollTo(y: max(0, top - hourHeight))
    }
}

private struct TimelineColumnHeaders: View {
    private enum Layout {
        /// A marked day is muted, not hidden.
        static let dayOffOpacity = 0.7
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let columns: [TimelineColumn]

    private var format: TimelineFormat { TimelineFormat(locale: locale, calendar: model.calendar) }

    var body: some View {
        HStack(spacing: 0) {
            Text(model.calendar.timeZone.abbreviation(for: model.now) ?? "")
                .chronoFont(.micro)
                .foregroundStyle(theme.colors.textSecondary)
                .frame(width: GridLayout.gutter)
            ForEach(columns) { column in
                switch column {
                case .day(let day, _): header(day)
                case .folded(let days): folded(days)
                }
            }
        }
        .padding(.vertical, Spacing.md)
    }

    private func header(_ day: DayKey) -> some View {
        let isToday = day == model.today
        let logged = format.hours(model.logged(on: day))
        let kind = model.dayOff(on: day)
        let holiday = model.holidayName(on: day)
        return Button {
            model.headerClicked(day)
        } label: {
            VStack(spacing: Spacing.xxs) {
                Text(format.weekday(day)).chronoFont(.label)
                Text(format.monthDay(day)).chronoFont(.caption)
                Text(logged).chronoFont(.monoCaption)
            }
            .foregroundStyle(isToday ? theme.colors.accentPrimary : theme.colors.textPrimary)
            .opacity(kind == nil && holiday == nil ? 1 : Layout.dayOffOpacity)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.xs)
            .background(
                day == model.selectedDay ? theme.colors.surfaceHigh : Color.clear,
                in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            ([format.spokenDay(day), logged] + (kind.map { [DayOffStrings.name($0)] } ?? [])
                + (holiday.map { [TimelineStrings.publicHoliday($0)] } ?? [])).joined(separator: ", ")
        )
        .accessibilityAddTraits(day == model.selectedDay ? .isSelected : [])
    }

    private func folded(_ days: [DayKey]) -> some View {
        let logged = format.hours(days.reduce(.zero) { $0 + model.logged(on: $1) })
        return Button {
            model.isWeekendOpened = true
        } label: {
            VStack(spacing: Spacing.xxs) {
                Text(TimelineStrings.weekend).chronoFont(.label)
                Text(logged).chronoFont(.monoCaption)
            }
            .foregroundStyle(theme.colors.textSecondary)
            .frame(width: GridLayout.foldedWidth)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TimelineStrings.showWeekend)
    }
}

private struct TimelineGridBody: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let columns: [TimelineColumn]
    @State private var drag: GridDrag?

    var body: some View {
        let hourHeight = GridLayout.hourHeight(zoomStep: model.zoomStep)
        HStack(alignment: .top, spacing: 0) {
            gutter(hourHeight)
            ForEach(columns) { column in
                switch column {
                case .day(let day, let blocks):
                    TimelineDayColumn(model: model, day: day, blocks: blocks, drag: $drag)
                        .frame(maxWidth: .infinity)
                case .folded:
                    theme.colors.surfaceLow
                        .frame(width: GridLayout.foldedWidth)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: hourHeight * TimelineLayout.hoursPerDay)
    }

    private func gutter(_ hourHeight: CGFloat) -> some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        return VStack(spacing: 0) {
            ForEach(0..<Int(TimelineLayout.hoursPerDay), id: \.self) { hour in
                Text(format.hour(hour, on: model.selectedDay))
                    .chronoFont(.micro)
                    .foregroundStyle(theme.colors.textSecondary)
                    .frame(width: GridLayout.gutter, height: hourHeight, alignment: .top)
            }
        }
        .accessibilityHidden(true)
    }
}
