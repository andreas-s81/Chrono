import ChronoCore
import ChronoDesign
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("TagsScreenViewModel: cards and tiles", .timeLimit(.minutes(1)))
@MainActor
struct TagsScreenViewModelTests {
    private let stores = InMemoryStores()
    private let days = ManualDayChangeSource()
    private let time = ManualTimeSource(saturday)
    private let scratch: ScratchDefaults

    init() throws {
        scratch = try ScratchDefaults()
    }

    private func makeModel(_ using: Stores) -> TagsScreenViewModel {
        TagsScreenViewModel(
            context: .init(
                stores: using, timer: TimerService(activeSession: using.activeSession, time: time), days: days,
                time: time, calendar: testCalendar),
            presets: TagPalette.presets, defaults: scratch.defaults)
    }

    private func start() -> (TagsScreenViewModel, Task<Void, Never>) {
        let model = makeModel(stores.stores)
        return (model, Task { await model.run() })
    }

    @Test("Tiles add up the active tags' targets, this week and all time (spec tags D7, criterion 4)")
    func tiles() async throws {
        let targets: [Duration] = [.hours(18), .hours(7), .hours(4), .hours(3), .hours(5)]
        var tags: [Tag] = []
        for (index, target) in targets.enumerated() {
            let item = tag("t\(index)", order: index, target: target)
            try await stores.tags.insert(item)
            tags.append(item)
        }
        try await stores.tags.insert(tag("archived", order: 9, target: .hours(10), archived: true))
        try await stores.entries.insert(entry(atHours(-2), minutes: 60, tags: [tags[0], tags[1]]))
        try await stores.entries.insert(entry(atHours(-3), minutes: 30, tags: []))
        try await stores.entries.insert(entry(atHours(-24 * 30), minutes: 120, tags: [tags[2]]))

        let (model, task) = start()
        defer { task.cancel() }

        await eventually { model.isLoaded }
        #expect(model.tiles.weeklyTargetCap == .hours(37))
        #expect(model.tiles.capText(locale: Locale(identifier: "en_US_POSIX")) == "37.0 hrs/wk")
        #expect(model.tiles.thisWeek == EntryTotals(entryCount: 2, activeDuration: .minutes(90)))
        #expect(model.tiles.allTime == EntryTotals(entryCount: 3, activeDuration: .minutes(210)))
        #expect(model.activeCount == 5)
    }

    @Test("Cards follow tag order and show weekly progress against the target (criterion 3)")
    func cards() async throws {
        let writing = tag("writing", order: 0, target: .hours(4))
        let reading = tag("reading", order: 1)
        try await stores.tags.insert(writing)
        try await stores.tags.insert(reading)
        try await stores.entries.insert(entry(atHours(-2), minutes: 210, tags: [writing]))

        let (model, task) = start()
        defer { task.cancel() }
        await eventually { model.cards.count == 2 }

        let card = model.cards[0]
        #expect(card.tag.id == writing.id)
        #expect(card.progress == TagProgress(logged: .minutes(210), target: .hours(4)))
        #expect(card.progress?.percentText(locale: Locale(identifier: "en_US_POSIX")) == "88%")
        #expect(card.allTime == .minutes(210))
        #expect(model.cards[1].progress == nil)

        try await stores.entries.insert(entry(atHours(-1), minutes: 60, tags: [writing]))
        await eventually { model.cards.first?.weekLogged == .minutes(270) }
        #expect(model.cards[0].progress?.isOver == true)
        #expect(model.cards[0].progress?.percentText(locale: Locale(identifier: "en_US_POSIX")) == "113%")
    }

    @Test("Archived tags are not shown as cards by default")
    func archivedHidden() async throws {
        try await stores.tags.insert(tag("active", order: 0))
        try await stores.tags.insert(tag("old", order: 1, archived: true))
        let (model, task) = start()
        defer { task.cancel() }

        await eventually { model.isLoaded }
        #expect(model.cards.map(\.tag.name) == ["active"])
    }

    @Test("No tags at all gives the empty state")
    func emptyStore() async throws {
        let (model, task) = start()
        defer { task.cancel() }

        await eventually { model.isLoaded }
        #expect(model.cards.isEmpty)
        #expect(model.isEmpty)
    }

    @Test("Create and Edit open the sheet in the right mode, with every tag known to it")
    func presentsEditor() async throws {
        let writing = tag("writing", order: 0, kind: "Personal")
        try await stores.tags.insert(writing)
        try await stores.tags.insert(tag("old", order: 1, kind: "Ops", archived: true))
        let (model, task) = start()
        defer { task.cancel() }
        await eventually { model.isLoaded }

        model.presentCreate()
        await eventually { model.editor != nil }
        #expect(model.editor?.mode == .create)
        #expect(model.editor?.kindSuggestions == ["Ops", "Personal"])
        model.presentEdit(writing.id)
        await eventually { model.editor?.mode != .create }
        #expect(model.editor?.mode == .edit(writing))
    }

    @Test("The sheet knows every tag even when asked for before the screen has loaded")
    func presentsBeforeLoad() async throws {
        try await stores.tags.insert(tag("writing", order: 0, kind: "Ops"))
        let model = makeModel(stores.stores)

        model.presentCreate()
        await eventually { model.editor != nil }
        #expect(model.editor?.kindSuggestions == ["Ops"])
    }

    @Test("A load failure is shown, not swallowed")
    func failure() async throws {
        let model = makeModel(stores.withFailingTags)
        let task = Task { await model.run() }
        defer { task.cancel() }

        await eventually { model.failureMessage != nil }
    }
}
