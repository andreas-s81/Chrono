import Foundation

/// How many entries a set holds and their active time.
public struct EntryTotals: Sendable, Equatable {
    public var entryCount: Int
    public var activeDuration: Duration

    public init(entryCount: Int, activeDuration: Duration) {
        self.entryCount = entryCount
        self.activeDuration = activeDuration
    }

    /// No entries.
    public static let none = EntryTotals(entryCount: 0, activeDuration: .zero)
}

/// Totals over the entries that start in an interval (spec tags D4).
public struct EntryTotalsReport: Sendable, Equatable {
    /// Every entry once, tagged or not.
    public var overall: EntryTotals
    /// Per tag; an entry with two tags counts for both. Tags without entries are absent.
    public var byTag: [Tag.ID: EntryTotals]

    public init(overall: EntryTotals, byTag: [Tag.ID: EntryTotals]) {
        self.overall = overall
        self.byTag = byTag
    }

    /// The report for `entries` that start in `interval` (all of them when `nil`). The in-memory store uses it; the
    /// GRDB store computes the same in SQL.
    public init(entries: some Sequence<TimeEntry>, startingIn interval: DateInterval?) {
        var overall = EntryTotals.none
        var byTag: [Tag.ID: EntryTotals] = [:]
        for entry in entries where interval.map({ EntryRules.startsIn(entry, $0) }) ?? true {
            overall.add(entry)
            for tagID in entry.tagIDs { byTag[tagID, default: .none].add(entry) }
        }
        self.init(overall: overall, byTag: byTag)
    }
}

extension EntryTotals {
    fileprivate mutating func add(_ entry: TimeEntry) {
        entryCount += 1
        activeDuration += entry.activeDuration
    }
}
