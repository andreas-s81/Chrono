import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The timeline's view model on fakes. Today is Wednesday 9 December 2026, 15:00; the week starts on Monday.
@MainActor
struct TimelineHarness {
    let timerHarness: TimerControlsHarness
    let defaults: ScratchDefaults
    let model: TimelineViewModel
    let other = ChronoCore.Tag(name: "review", colorHex: "#4ea8de", sortOrder: 1)

    var stores: Stores { timerHarness.stores }
    var time: ManualTimeSource { timerHarness.time }
    var controls: TimerControlsViewModel { timerHarness.model }
    var tag: ChronoCore.Tag { timerHarness.tag }

    init() async throws {
        timerHarness = try await TimerControlsHarness()
        defaults = try ScratchDefaults()
        timerHarness.time.now = december(9, 15)
        model = TimelineViewModel(
            stores: timerHarness.stores, controls: timerHarness.model,
            targets: DailyTargetService(stores: timerHarness.stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar, defaults: defaults.defaults)
        try await stores.tags.insert(other)
    }

    func insert(
        _ title: String, day: Int, from: (Int, Int), to: (Int, Int), tags: [UUID] = [], notes: String? = nil
    ) async throws -> TimeEntry {
        let entry = ManualEntry.entry(
            title: title, startedAt: december(day, from.0, from.1), endedAt: december(day, to.0, to.1),
            tagIDs: tags, notes: notes)
        try await stores.entries.insert(entry)
        return entry
    }

    var allEntries: [TimeEntry] {
        get async throws { try await timerHarness.entries }
    }

    /// Follows the stores the way the screen does, until the returned task is cancelled.
    func following() async -> Task<Void, Never> {
        let screen = Task { await model.follow() }
        let timer = Task { await controls.run() }
        await eventually { model.isLoaded && !model.targets.isEmpty && controls.tags.count == 2 }
        return Task {
            await withTaskCancellationHandler {
                await screen.value
            } onCancel: {
                screen.cancel()
                timer.cancel()
            }
        }
    }
}

private func day(_ number: Int) -> DayKey { DayKey(year: 2026, month: 12, day: number) }

@Suite("TimelineViewModel (spec timeline criteria 1, 2, 6, 7, 9)", .timeLimit(.minutes(1)))
@MainActor
struct TimelineViewModelTests {
    @Test("Opens on this week with today selected; moving goes by the view's unit and Today returns")
    func navigation() async throws {
        let model = try await TimelineHarness().model
        #expect(model.scope == .week)
        #expect(model.selectedDay == day(9))
        #expect(model.weekDays.first == day(7))
        #expect(model.range == DayKey(year: 2026, month: 11, day: 30)...day(13))

        model.selection = .session
        model.move(by: -1)
        #expect(model.selectedDay == day(2))
        #expect(model.selection == nil)
        model.show(.day)
        model.move(by: 1)
        #expect(model.selectedDay == day(3))
        model.show(.month)
        #expect(model.days.count == 31)
        #expect(model.range.lowerBound == DayKey(year: 2026, month: 11, day: 23))
        #expect(model.leadingBlanks == 1)
        model.goToToday()
        #expect(model.selectedDay == day(9))
        model.open(day: day(14))
        #expect(model.scope == .day)
        #expect(model.days == [day(14)])
    }

    @Test("Weekend days fold into one strip until one has something or you open it")
    func weekend() async throws {
        let harness = try await TimelineHarness()
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model

        #expect(model.columns.count == 6)
        #expect(model.columns.last == .folded([day(12), day(13)]))
        model.isWeekendOpened = true
        #expect(model.columns.count == 7)
        model.headerClicked(day(12))
        #expect(!model.isWeekendOpened, "an opened weekend day's header folds the weekend")
        #expect(model.selectedDay == day(9))
        model.headerClicked(day(10))
        #expect(model.selectedDay == day(10))
        model.isWeekendOpened = false
        _ = try await harness.insert("weekend work", day: 12, from: (10, 0), to: (11, 0))
        await eventually { model.columns.count == 7 }
        #expect(model.logged(on: day(12)) == .hours(1))
        #expect(model.breakdownDays.contains(day(12)))
        #expect(!model.breakdownDays.contains(day(13)))
    }

    @Test("The selected day follows midnight while it is today, and stays put once you picked another")
    func midnight() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let days = ManualDayChangeSource()
        let following = Task { await model.followDays(days) }
        defer { following.cancel() }
        await eventually { days.subscriberCount == 1 }
        harness.time.now = december(10, 0, 1)
        days.send()
        await eventually { model.today == day(10) }
        #expect(model.selectedDay == day(10))

        model.select(day: day(8))
        harness.time.now = december(11, 9)
        days.send()
        await eventually { model.today == day(11) }
        #expect(model.selectedDay == day(8))
        model.goToToday()
        harness.time.now = december(12, 9)
        days.send()
        await eventually { model.today == day(12) }
        #expect(model.selectedDay == day(12))
    }

    @Test("Over Sunday night the data range moves to the new week, so the screen refetches (D2)")
    func rangeFollowsTheDay() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let days = ManualDayChangeSource()
        let following = Task { await model.followDays(days) }
        defer { following.cancel() }
        await eventually { days.subscriberCount == 1 }
        harness.time.now = december(13, 23, 59)
        days.send()
        await eventually { model.today == day(13) }
        let sunday = model.range
        harness.time.now = december(14, 0, 1)
        #expect(model.range == sunday, "nothing moves until the day change arrives")
        days.send()
        await eventually { model.today == day(14) }
        #expect(model.range != sunday)
        #expect(model.weekDays.first == day(14))
    }

    @Test("With a Sunday-first week each run of weekend days is its own strip")
    func sundayFirst() async throws {
        let harness = try await TimelineHarness()
        var calendar = scheduleCalendar
        calendar.firstWeekday = 1
        let model = TimelineViewModel(
            stores: harness.stores, controls: harness.controls,
            targets: DailyTargetService(stores: harness.stores, calendar: calendar), calendar: calendar,
            defaults: harness.defaults.defaults)

        #expect(model.columns.first == .folded([day(6)]))
        #expect(model.columns.last == .folded([day(12)]))
        #expect(model.columns.count == 7)
    }

    @Test("Untagged time has its own part of the bar")
    func untaggedBar() async throws {
        let harness = try await TimelineHarness()
        _ = try await harness.insert("tagged", day: 7, from: (9, 0), to: (10, 0), tags: [harness.tag.id])
        _ = try await harness.insert("plain", day: 8, from: (9, 0), to: (12, 0))
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model
        await eventually { model.rows.count == 2 }

        #expect(model.summary.untagged == .hours(3))
        let bar = model.barSegments(of: model.summary)
        #expect(bar.map(\.tag?.name) == ["deepwork", nil])
        #expect(abs((bar.last?.width ?? 0) - 3.0 / 40) < 0.000_001)
        #expect(model.barSegments(of: WeekSummary(days: model.weekDays)).isEmpty)
    }

    @Test("Week figures, the legend and the filter; filtering leaves the figures alone")
    func figures() async throws {
        let harness = try await TimelineHarness()
        let tagged = try await harness.insert("a", day: 7, from: (7, 0), to: (9, 0), tags: [harness.tag.id])
        let both = try await harness.insert(
            "b", day: 8, from: (9, 0), to: (10, 0), tags: [harness.tag.id, harness.other.id])
        _ = try await harness.insert("last week", day: 1, from: (9, 0), to: (10, 0))
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model
        await eventually { model.rows.count == 3 }

        #expect(model.summary.logged == .hours(3))
        #expect(model.summary.target == .hours(40))
        #expect(model.summary.change == .hours(2))
        #expect(model.legend.map(\.tag.name) == ["deepwork", "review"])
        #expect(model.legend.map(\.duration) == [.hours(3), .hours(1)])
        // 3 of 40 hours, shared as the figures are: deepwork 3 h, review 1 h.
        let bar = model.barSegments(of: model.summary)
        #expect(bar.map(\.tag?.name) == ["deepwork", "review"])
        #expect(abs(bar.reduce(0) { $0 + $1.width } - 3.0 / 40) < 0.000_001)
        #expect(abs((bar.first?.width ?? 0) - 3.0 / 40 * 3 / 4) < 0.000_001)
        #expect(model.openingHour(of: model.columns) == 7)

        model.toggleFilter(harness.other.id)
        #expect(model.isDimmed(.entry(tagged)))
        #expect(!model.isDimmed(.entry(both)))
        #expect(model.summary.logged == .hours(3))
        model.move(by: 1)
        #expect(model.filter == nil)
        model.move(by: -1)
        model.toggleFilter(harness.other.id)
        #expect(model.filter == nil)
        #expect(model.tags(of: both.tagIDs).count == 2)
        #expect(model.monthDays.count == 7)
    }

    @Test("The selected block names what it overlaps")
    func overlaps() async throws {
        let harness = try await TimelineHarness()
        let first = try await harness.insert("a", day: 9, from: (9, 0), to: (11, 0))
        let second = try await harness.insert("b", day: 9, from: (10, 0), to: (12, 0))
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model
        await eventually { model.rows.count == 2 }

        model.selection = .entry(first.id)

        #expect(model.selectedRow == .entry(first))
        #expect(model.selectionOverlaps == [.entry(second)])
        #expect(model.overlaps(.entry(second)))
        model.selection = nil
        #expect(model.selectionOverlaps.isEmpty)
    }

    @Test("The zoom step is remembered; a bad saved one means an hour")
    func zoom() async throws {
        let harness = try await TimelineHarness()
        #expect(harness.model.zoomStep == 60)
        harness.model.zoomStep = 15
        #expect(harness.defaults.defaults.integer(forKey: TimelineDefaultsKey.zoom) == 15)
        harness.defaults.defaults.set(7, forKey: TimelineDefaultsKey.zoom)
        let next = TimelineViewModel(
            stores: harness.stores, controls: harness.controls,
            targets: DailyTargetService(stores: harness.stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar, defaults: harness.defaults.defaults)
        #expect(next.zoomStep == 60)
    }
}

@Suite("Timeline editing (spec timeline criteria 4, 5, 7, 8, 11)", .timeLimit(.minutes(1)))
@MainActor
struct TimelineEditingViewModelTests {
    @Test("A drag opens the sheet with its snapped times; nothing exists until Save")
    func drag() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model

        model.endDrag(on: day(8), from: 14.2, to: 16.4)

        let editor = try #require(model.editor)
        #expect(editor.mode == .newEntry)
        #expect(editor.startedAt == december(8, 14))
        #expect(editor.endedAt == december(8, 17))
        #expect(model.selectedDay == day(8))
        #expect(model.isEditorOpen)
        #expect(try await harness.allEntries.isEmpty)
        #expect(await editor.save())
        #expect(try await harness.allEntries.count == 1)

        model.endDrag(on: day(9), from: 9, to: 10)
        #expect(model.editor === editor)
        model.editor = nil
        model.endDrag(on: day(10), from: 9, to: 10)
        #expect(model.editor == nil)
        model.zoomStep = 15
        #expect(model.draggedSpan(on: day(9), from: 9.1, to: 9.2)?.duration == 900)
    }

    @Test("Add Entry uses the selected day: ending now today, at the core window on an empty past day, not ahead")
    func add() async throws {
        let model = try await TimelineHarness().model

        model.presentNewEntry()
        #expect(model.editor?.startedAt == december(9, 14, 30))
        #expect(model.editor?.endedAt == december(9, 15))
        model.editor = nil
        model.select(day: day(8))
        model.presentNewEntry()
        #expect(model.editor?.startedAt == december(8, 9))
        #expect(model.editor?.endedAt == december(8, 9, 30))
        model.editor = nil
        model.select(day: day(10))
        #expect(!model.canAddEntry)
        model.presentNewEntry()
        #expect(model.editor == nil)
    }

    @Test("Edit, Duplicate and Delete work on the selected entry")
    func editDuplicateDelete() async throws {
        let harness = try await TimelineHarness()
        let entry = try await harness.insert(
            "Design", day: 7, from: (9, 0), to: (10, 30), tags: [harness.tag.id], notes: "tokens")
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model

        model.edit(.entry(entry))
        #expect(model.editor?.mode == .entry(entry))
        model.editor = nil

        model.duplicate(entry)
        let copy = try #require(model.editor)
        #expect(copy.mode == .newEntry)
        #expect((copy.title, copy.notes) == ("Design", "tokens"))
        #expect(copy.tagIDs == [harness.tag.id])
        #expect((copy.startedAt, copy.endedAt) == (december(7, 10, 30), december(7, 12)))
        model.editor = nil

        model.selection = .entry(entry.id)
        model.requestDelete(entry)
        #expect(model.pendingDeletion == entry)
        await model.delete(entry)
        #expect(model.selection == nil)
        #expect(try await harness.allEntries.isEmpty)
        await model.delete(entry)
        #expect(model.failure != nil)

        await harness.controls.start()
        await eventually { harness.controls.session != nil }
        let session = try #require(harness.controls.session)
        model.edit(.session(session))
        #expect(model.editor?.mode == .session(session))
    }

    @Test("A preset creates its entry on the selected day at once and selects it")
    func presets() async throws {
        let harness = try await TimelineHarness()
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model
        let review = try #require(QuickPreset.all.first)
        #expect(QuickPreset.all.map(\.length) == [.minutes(45), .minutes(75), .minutes(30), .minutes(60)])

        await model.apply(review)

        let created = try #require(try await harness.allEntries.first)
        #expect(created.title == "Review")
        #expect((created.startedAt, created.endedAt) == (december(9, 14, 15), december(9, 15)))
        #expect(model.selection == .entry(created.id))
        model.select(day: day(11))
        await model.apply(review)
        #expect(try await harness.allEntries.count == 1)
    }

    @Test("A second click on a preset while the first is being stored makes no second entry")
    func presetTwice() async throws {
        let harness = try await TimelineHarness()
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model
        let review = try #require(QuickPreset.all.first)
        async let first: Void = model.apply(review)
        async let second: Void = model.apply(review)
        _ = await (first, second)
        #expect(try await harness.allEntries.count == 1)
    }

    @Test("A target that can't be stored goes back to what the store holds")
    func targetRollsBack() async throws {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession, settings: memory.settings,
            targetOverrides: FailingOverrideStore(), holidays: memory.holidays)
        let time = ManualTimeSource(december(9, 15))
        let controls = TimerControlsViewModel(
            stores: stores, timer: TimerService(activeSession: stores.activeSession, time: time), time: time)
        let defaults = try ScratchDefaults()
        let model = TimelineViewModel(
            stores: stores, controls: controls, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar, defaults: defaults.defaults)

        await model.adjustTarget(on: day(9), by: 1)

        #expect(model.failure != nil)
        #expect(!model.isOverridden(day(9)))
        #expect(model.target(on: day(9)) == .zero)
    }

    @Test("− and + move a day's target in 15 minute steps within limits, and Reset restores it")
    func targets() async throws {
        let harness = try await TimelineHarness()
        let following = await harness.following()
        defer { following.cancel() }
        let model = harness.model

        await model.adjustTarget(on: day(9), by: 1)
        await model.adjustTarget(on: day(9), by: 1)
        #expect(model.target(on: day(9)) == .minutes(510))
        #expect(model.isOverridden(day(9)))
        #expect(try await harness.stores.targetOverrides.overrides(in: day(9)...day(9))[day(9)] == .minutes(510))

        await model.adjustTarget(on: day(9), by: 100)
        #expect(model.target(on: day(9)) == .hours(16))
        await model.adjustTarget(on: day(9), by: -100)
        #expect(model.target(on: day(9)) == .zero)
        await model.adjustTarget(on: day(9), by: -1)
        #expect(model.target(on: day(9)) == .zero)

        await model.resetTarget(on: day(9))
        #expect(model.target(on: day(9)) == .hours(8), "the planned target shows at once")
        await eventually { model.target(on: day(9)) == .hours(8) && !model.isOverridden(day(9)) }
    }
}

/// A `TargetOverrideStore` that reads nothing and refuses every write.
private struct FailingOverrideStore: TargetOverrideStore {
    struct Failure: Error {}

    func overrides(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration] { [:] }
    func setOverride(_ target: Duration?, for day: DayKey) async throws { throw Failure() }
    func observeOverrides(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: Duration], any Error> {
        AsyncThrowingStream { $0.yield([:]) }
    }
}
