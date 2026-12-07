import ChronoCore
import ChronoDesign
import SwiftUI

/// One day of the grid: lines, the drag layer, its blocks and, today, the current time.
struct TimelineDayColumn: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let day: DayKey
    let blocks: [TimelineBlock]
    @Binding var drag: GridDrag?

    private var hourHeight: CGFloat { GridLayout.hourHeight(zoomStep: model.zoomStep) }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                if !model.allDayItems(on: day).isEmpty {
                    // A day off or a holiday is shaded down its whole column, as a calendar shades time away.
                    theme.colors.surfaceLow.accessibilityHidden(true)
                }
                lines
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(dragToCreate)
                    .accessibilityHidden(true)
                ghost
                ForEach(blocks) { block in
                    let width = proxy.size.width / CGFloat(block.laneCount)
                    let height = max(GridLayout.minimumBlock, CGFloat(block.endHour - block.startHour) * hourHeight)
                    TimelineBlockView(model: model, block: block, height: height, hourHeight: hourHeight)
                        .frame(width: max(0, width - GridLayout.laneGap), height: height)
                        .offset(x: CGFloat(block.lane) * width, y: CGFloat(block.startHour) * hourHeight)
                }
                nowLine
            }
        }
        .overlay(alignment: .leading) { theme.colors.borderSubtle.frame(width: 1) }
    }

    private var lines: some View {
        let slotHeight = GridLayout.hourHeightAtSixty
        let color = theme.colors.borderSubtle
        return Canvas { context, size in
            var path = Path()
            for y in stride(from: 0, through: size.height, by: slotHeight) {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(color), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private var dragToCreate: some Gesture {
        DragGesture(minimumDistance: GridLayout.dragDistance)
            .onChanged { value in
                drag = GridDrag(
                    day: day, from: value.startLocation.y / hourHeight, to: value.location.y / hourHeight)
            }
            .onEnded { value in
                drag = nil
                model.endDrag(
                    on: day, from: value.startLocation.y / hourHeight, to: value.location.y / hourHeight)
            }
    }

    @ViewBuilder private var ghost: some View {
        if let drag, drag.day == day, let span = model.draggedSpan(on: day, from: drag.from, to: drag.to),
            let bounds = TimelineSpan.interval(of: [day], calendar: model.calendar)
        {
            let from = TimelineLayout.wallClockHour(of: span.start, in: bounds, calendar: model.calendar)
            let to = TimelineLayout.wallClockHour(of: span.end, in: bounds, calendar: model.calendar)
            let format = TimelineFormat(locale: locale, calendar: model.calendar)
            VStack(spacing: Spacing.xxs) {
                Text(TimelineStrings.logTime).chronoFont(.label)
                Text(format.range(span.start, span.end)).chronoFont(.monoCaption)
            }
            .frame(maxWidth: .infinity, minHeight: CGFloat(to - from) * hourHeight)
            .modifier(BlockSurface(color: theme.colors.rgba.accentPrimary, emphasis: .outlined))
            .offset(y: CGFloat(from) * hourHeight)
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder private var nowLine: some View {
        if day == model.today, let bounds = TimelineSpan.interval(of: [day], calendar: model.calendar) {
            let hour = TimelineLayout.wallClockHour(of: model.now, in: bounds, calendar: model.calendar)
            HStack(spacing: 0) {
                Circle().frame(width: GridLayout.nowDot, height: GridLayout.nowDot)
                Rectangle().frame(height: 1)
            }
            .foregroundStyle(theme.colors.accentPrimary)
            .offset(y: CGFloat(hour) * hourHeight - GridLayout.nowDot / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
