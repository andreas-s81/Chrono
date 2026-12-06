import ChronoCore
import Foundation

/// The tag legend, the week bar and the tag filter (spec timeline D14, D15).
extension TimelineViewModel {
    public var legend: [LegendItem] {
        var totals: [ChronoCore.Tag.ID: Duration] = [:]
        for row in shownRows {
            for id in row.tagIDs { totals[id, default: .zero] += row.activeDuration(at: time.now) }
        }
        return controls.tags.compactMap { tag in totals[tag.id].map { LegendItem(tag: tag, duration: $0) } }
    }

    /// The week's progress bar: filled to logged over target, shared among the tags and the untagged time in
    /// proportion to their figures (D15).
    public func barSegments(of summary: WeekSummary) -> [BarSegment] {
        var parts: [(ChronoCore.Tag?, Duration)] = controls.tags.compactMap { tag in
            summary.perTag[tag.id].map { (tag, $0) }
        }
        if summary.untagged > .zero { parts.append((nil, summary.untagged)) }
        let total = parts.reduce(.zero) { $0 + $1.1 }
        guard total > .zero else { return [] }
        let fill = summary.filledFraction
        return parts.map { BarSegment(tag: $0.0, width: fill * ($0.1 / total)) }
    }

    /// The tag the other blocks are dimmed for; none once nothing shown carries it.
    public var filter: ChronoCore.Tag.ID? {
        get { chosenFilter.flatMap { id in shownRows.contains { $0.tagIDs.contains(id) } ? id : nil } }
        set { chosenFilter = newValue }
    }

    public func toggleFilter(_ id: ChronoCore.Tag.ID) {
        filter = filter == id ? nil : id
    }

    public func isDimmed(_ row: LogRow) -> Bool {
        filter.map { !row.tagIDs.contains($0) } ?? false
    }

    public func tags(of ids: [ChronoCore.Tag.ID]) -> [ChronoCore.Tag] {
        controls.tags.filter { ids.contains($0.id) }
    }
}
