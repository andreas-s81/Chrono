import ChronoCore
import Foundation

/// One tag card or table row: the tag and its numbers (spec tags "Grid").
public struct TagCardModel: Identifiable, Equatable, Sendable {
    public let tag: Tag
    public let weekLogged: Duration
    public let allTime: Duration
    /// How many entries carry the tag, ever; the delete confirmation says it (spec tags D6).
    public let entryCount: Int
    /// `nil` when the tag has no weekly target ("No target").
    public let progress: TagProgress?

    public var id: Tag.ID { tag.id }

    /// One card per tag of `snapshot`, archived ones included, in order.
    static func cards(of snapshot: TagsSnapshot) -> [TagCardModel] {
        snapshot.tags.map { tag in
            let week = snapshot.week.byTag[tag.id]?.activeDuration ?? .zero
            let allTime = snapshot.allTime.byTag[tag.id] ?? .none
            return TagCardModel(
                tag: tag, weekLogged: week, allTime: allTime.activeDuration, entryCount: allTime.entryCount,
                progress: TagProgress.make(logged: week, target: tag.weeklyTarget))
        }
    }
}

/// The three summary tiles (spec tags D7).
public struct TagsTiles: Equatable, Sendable {
    /// The sum of the active tags' weekly targets.
    public var weeklyTargetCap: Duration = .zero
    /// Everything logged this week, tagged or not.
    public var thisWeek: EntryTotals = .none
    /// Everything ever logged.
    public var allTime: EntryTotals = .none

    /// The cap as the tile shows it: "37.0 hrs/wk" (spec tags D7).
    public func capText(locale: Locale) -> String {
        let hours = Double(weeklyTargetCap.components.seconds) / Self.secondsPerHour
        return TagsStrings.hoursPerWeek(hours.formatted(.number.precision(.fractionLength(1)).locale(locale)))
    }

    private static let secondsPerHour = Double(Duration.hours(1).components.seconds)
}

/// A delete waiting for confirmation (spec tags D6).
public struct TagDeletion: Identifiable, Equatable, Sendable {
    public let tag: Tag
    public let entryCount: Int

    public var id: Tag.ID { tag.id }
}
