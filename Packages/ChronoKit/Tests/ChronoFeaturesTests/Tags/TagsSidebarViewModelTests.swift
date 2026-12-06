import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("TagsSidebarViewModel (spec tags D14)", .timeLimit(.minutes(1)))
@MainActor
struct TagsSidebarViewModelTests {
    private let stores = InMemoryStores()
    private let days = ManualDayChangeSource()
    private let time = ManualTimeSource(saturday)
    private let posix = Locale(identifier: "en_US_POSIX")

    private func start() -> (TagsSidebarViewModel, Task<Void, Never>) {
        let model = TagsSidebarViewModel(stores: stores.stores, days: days, time: time, calendar: testCalendar)
        return (model, Task { await model.run() })
    }

    @Test("Rows list active tags in order with this week's committed hours")
    func rowsInOrder() async throws {
        let (engineering, design, old) = (
            tag("Engineering", order: 1), tag("Design", order: 0), tag("old", order: 2, archived: true)
        )
        for item in [engineering, design, old] { try await stores.tags.insert(item) }
        try await stores.entries.insert(entry(atHours(-24), minutes: 18 * 60 + 20, tags: [engineering]))
        try await stores.entries.insert(entry(atHours(-24 * 7), minutes: 600, tags: [engineering]))  // last week
        try await stores.entries.insert(entry(atHours(-2), minutes: 45, tags: [design, old]))

        let (model, task) = start()
        defer { task.cancel() }

        await eventually { model.rows.count == 2 }
        #expect(model.rows.map(\.name) == ["Design", "Engineering"])
        #expect(model.rows.map(\.weekLogged) == [.minutes(45), .minutes(18 * 60 + 20)])
        #expect(model.rows[1].hoursText(locale: posix) == "18h")
    }

    @Test("The sidebar's feed leaves the all-time totals unread; the screen's reads them")
    func noAllTimeTotals() async throws {
        let engineering = tag("Engineering", order: 0)
        try await stores.tags.insert(engineering)
        try await stores.entries.insert(entry(atHours(-24 * 30), minutes: 600, tags: [engineering]))
        var sidebar = TagsFeed(stores: stores.stores, days: days, time: time, calendar: testCalendar)
        sidebar.includesAllTime = false
        let screen = TagsFeed(stores: stores.stores, days: days, time: time, calendar: testCalendar)
        var snapshots: [Bool: TagsSnapshot] = [:]
        let tasks = [(sidebar, false), (screen, true)].map { feed, key in
            Task { await feed.run(update: { snapshots[key] = $0 }, fail: { _ in }) }
        }
        defer {
            for task in tasks { task.cancel() }
        }
        await eventually { snapshots.count == 2 }
        #expect(snapshots[false]?.allTime.byTag.isEmpty == true)
        #expect(snapshots[true]?.allTime.byTag[engineering.id]?.activeDuration == .minutes(600))
    }

    @Test("A new entry shows up without reloading")
    func followsChanges() async throws {
        let engineering = tag("Engineering", order: 0)
        try await stores.tags.insert(engineering)
        let (model, task) = start()
        defer { task.cancel() }
        await eventually { model.rows.first?.weekLogged == .zero }

        try await stores.entries.insert(entry(atHours(-1), minutes: 90, tags: [engineering]))

        await eventually { model.rows.first?.weekLogged == .minutes(90) }
    }

    @Test("A day change into a new week resets the hours")
    func weekRollsOver() async throws {
        let engineering = tag("Engineering", order: 0)
        try await stores.tags.insert(engineering)
        try await stores.entries.insert(entry(atHours(-1), minutes: 90, tags: [engineering]))
        let (model, task) = start()
        defer { task.cancel() }
        await eventually { model.rows.first?.weekLogged == .minutes(90) }

        time.now = atHours(48)  // Monday 2026-12-07 10:00
        days.send()

        await eventually { model.rows.first?.weekLogged == .zero }
    }

    @Test("Each row reads as name and hours for VoiceOver")
    func accessibilityLabel() async throws {
        let row = TagsSidebarRow(id: UUID(), name: "Engineering", colorHex: "#ff6b35", weekLogged: .minutes(1_100))
        #expect(row.accessibilityLabel(locale: posix) == "Engineering, 18 hours this week")
    }

    @Test("When tags can't be read, the list says so instead of staying silently empty")
    func failureIsShown() async throws {
        let model = TagsSidebarViewModel(stores: stores.withFailingTags, days: days, time: time, calendar: testCalendar)
        let task = Task { await model.run() }
        defer { task.cancel() }

        await eventually { model.hasFailed }
        #expect(model.rows.isEmpty)
    }
}
