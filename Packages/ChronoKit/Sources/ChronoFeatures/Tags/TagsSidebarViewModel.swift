import ChronoCore
import Foundation
import Observation

/// One tag in the sidebar: dot, name and this week's hours (spec tags D14).
public struct TagsSidebarRow: Identifiable, Equatable, Sendable {
    public let id: Tag.ID
    public let name: String
    public let colorHex: String
    public let weekLogged: Duration

    /// This week's hours as the row shows them: `18h`, `45m`.
    public func hoursText(locale: Locale) -> String {
        weekLogged.formatted(DurationFormat.hoursCompact.locale(locale))
    }

    /// "Engineering, 18 hours this week".
    public func accessibilityLabel(locale: Locale) -> String {
        TagsStrings.sidebarRowLabel(name, weekLogged.formatted(DurationFormat.hoursSpoken.locale(locale)))
    }
}

/// The PROJECTS & TAGS list in the sidebar: active tags in order with this week's committed hours.
@MainActor
@Observable
public final class TagsSidebarViewModel {
    public private(set) var rows: [TagsSidebarRow] = []
    /// Whether an observation failed. The list keeps its last rows and, if it has none, says it couldn't load.
    public private(set) var hasFailed = false

    private let feed: TagsFeed

    /// Built by the composition root with the app's stores and day-change source, or with fakes in tests.
    public init(stores: Stores, days: any DayChangeSource, time: any TimeSource, calendar: Calendar) {
        feed = TagsFeed(stores: stores, days: days, time: time, calendar: calendar, includesAllTime: false)
    }

    /// Follows the stores until cancelled; called from the view's `.task`.
    public func run() async {
        await feed.run(
            update: { [weak self] in self?.apply($0) },
            fail: { [weak self] error in
                self?.hasFailed = true
                LogCategory.tags.logger.error("Sidebar tags failed: \(String(describing: error), privacy: .private)")
            })
    }

    private func apply(_ snapshot: TagsSnapshot) {
        hasFailed = false
        rows = snapshot.activeTags.map { tag in
            TagsSidebarRow(
                id: tag.id, name: tag.name, colorHex: tag.colorHex,
                weekLogged: snapshot.week.byTag[tag.id]?.activeDuration ?? .zero)
        }
    }
}
