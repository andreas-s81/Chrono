import ChronoCore
import Foundation

/// What the tags screen and the sidebar show: every tag (archived included) with this week's and all-time totals.
struct TagsSnapshot: Equatable, Sendable {
    var tags: [Tag]
    var week: EntryTotalsReport
    var allTime: EntryTotalsReport

    /// The active tags, in order.
    var activeTags: [Tag] { tags.filter { !$0.isArchived } }
}

/// Observes tags and their totals, and starts over with the new week after every day change (spec tags D4, D5).
/// Shared by the screen and the sidebar so both count the same way.
struct TagsFeed: Sendable {
    let stores: Stores
    let days: any DayChangeSource
    let time: any TimeSource
    let calendar: Calendar
    /// The sidebar shows only this week: it leaves the all-time totals, a read over every entry, empty.
    var includesAllTime = true

    /// Runs until the calling task is cancelled, sending each complete snapshot to `update`. A failing
    /// observation is reported to `fail` once; the others keep running.
    func run(
        update: @escaping @MainActor (TagsSnapshot) -> Void,
        fail: @escaping @MainActor (any Error) -> Void
    ) async {
        while !Task.isCancelled {
            guard let week = TagWeek.interval(containing: time.now, calendar: calendar) else {
                await fail(TagsFeedError.noWeek)
                return
            }
            let assembler = await SnapshotAssembler(update: update)
            if !includesAllTime { await assembler.leaveAllTimeEmpty() }
            await observe(week: week, into: assembler, fail: fail)
        }
    }

    /// One week's observations; returns after the next day change, or when the task is cancelled.
    private func observe(
        week: DateInterval, into assembler: SnapshotAssembler, fail: @escaping @MainActor (any Error) -> Void
    ) async {
        let stores = stores
        await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                await forward(stores.tags.observeTags(includeArchived: true), fail) { assembler.tags = $0 }
            }
            group.addTask {
                await forward(stores.entries.observeTotals(startingIn: week), fail) { assembler.week = $0 }
            }
            if includesAllTime {
                group.addTask {
                    await forward(stores.entries.observeTotals(startingIn: nil), fail) { assembler.allTime = $0 }
                }
            }
            group.addTask { [days] in
                for await _ in days.dayChanges() { return true }
                return false
            }
            while let isDayChange = await group.next() {
                if isDayChange {
                    group.cancelAll()
                    return
                }
            }
        }
    }
}

/// Why the feed stopped.
enum TagsFeedError: Error {
    /// The injected calendar has no week for today; only a broken custom calendar can do this.
    case noWeek
}

/// Sends every value of `stream` to `apply` on the main actor; reports an error to `fail`. Returns `false`, so the
/// feed's task group knows it wasn't the day change that ended.
private func forward<Value: Sendable>(
    _ stream: AsyncThrowingStream<Value, any Error>,
    _ fail: @escaping @MainActor (any Error) -> Void,
    apply: @escaping @MainActor (Value) -> Void
) async -> Bool {
    do {
        for try await value in stream { await apply(value) }
    } catch is CancellationError {
        return false
    } catch {
        await fail(error)
    }
    return false
}

/// Collects the latest of the three observations and sends a snapshot once all three have arrived.
@MainActor
private final class SnapshotAssembler {
    private let update: @MainActor (TagsSnapshot) -> Void
    var tags: [Tag]? { didSet { send() } }
    var week: EntryTotalsReport? { didSet { send() } }
    var allTime: EntryTotalsReport? { didSet { send() } }

    init(update: @escaping @MainActor (TagsSnapshot) -> Void) {
        self.update = update
    }

    func leaveAllTimeEmpty() {
        allTime = EntryTotalsReport(overall: .none, byTag: [:])
    }

    private func send() {
        guard let tags, let week, let allTime else { return }
        update(TagsSnapshot(tags: tags, week: week, allTime: allTime))
    }
}
