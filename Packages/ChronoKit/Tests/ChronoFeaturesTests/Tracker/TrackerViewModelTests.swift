import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The screen's view model on fakes; today is Monday 7 December 2026.
@MainActor
struct TrackerHarness {
    let timerHarness: TimerControlsHarness
    let days = ManualDayChangeSource()
    let model: TrackerViewModel

    var stores: Stores { timerHarness.stores }
    var time: ManualTimeSource { timerHarness.time }
    var controls: TimerControlsViewModel { timerHarness.model }
    var tag: ChronoCore.Tag { timerHarness.tag }

    init() async throws {
        timerHarness = try await TimerControlsHarness()
        model = TrackerViewModel(
            stores: timerHarness.stores, controls: timerHarness.model,
            targets: DailyTargetService(stores: timerHarness.stores, calendar: scheduleCalendar), days: days,
            calendar: scheduleCalendar)
    }

    /// Three finished entries and a running session, and one entry yesterday.
    func loadSampleDay() async throws -> Task<Void, Never> {
        func entry(_ title: String, day: Int = 7, from: (Int, Int), to: (Int, Int), tags: [UUID] = []) -> TimeEntry {
            ManualEntry.entry(
                title: title, startedAt: december(day, from.0, from.1), endedAt: december(day, to.0, to.1),
                tagIDs: tags, notes: nil)
        }
        for item in [
            entry("Reading", from: (9, 45), to: (11, 30), tags: [tag.id]), entry("Sync", from: (11, 30), to: (12, 5)),
            entry("Design", from: (13, 0), to: (14, 15)), entry("Yesterday", day: 6, from: (9, 0), to: (11, 0)),
        ] {
            try await stores.entries.insert(item)
        }
        time.now = december(7, 14, 18)
        await controls.start()
        time.now = december(7, 15)
        let running = Task { await model.run() }
        let following = Task { await controls.run() }
        await eventually { model.isLoaded && model.target > .zero && controls.tags.count == 1 }
        return Task {
            await withTaskCancellationHandler {
                await running.value
            } onCancel: {
                running.cancel()
                following.cancel()
            }
        }
    }
}

@Suite("TrackerViewModel (spec tracker criteria 4, 5, 7)", .timeLimit(.minutes(1)))
@MainActor
struct TrackerViewModelTests {
    @Test("The sample day shows afternoon above morning with subtotals, and filters by tag")
    func log() async throws {
        let harness = try await TrackerHarness()
        let running = try await harness.loadSampleDay()
        defer { running.cancel() }
        let model = harness.model

        #expect(model.sections.map(\.block) == [.afternoon, .morning])
        #expect(model.sections[0].subtotal(at: model.now) == .minutes(75 + 42))
        #expect(model.sections[1].subtotal(at: model.now) == .minutes(140))
        #expect(model.filterTags == [harness.tag])
        #expect(model.tags(of: [harness.tag.id, UUID()]) == [harness.tag])

        model.filter = harness.tag.id
        #expect(model.sections.map(\.block) == [.morning])
        let reading = try #require(model.sections.first?.rows.first)
        guard case .entry(let entry) = reading else { return }
        model.requestDelete(entry)
        #expect(model.pendingDeletion == entry)
        await model.delete(entry)
        await eventually { model.rows.count == 3 }
        #expect(model.filter == nil)
        #expect(model.sections.count == 2)
    }

    @Test("Delete in the editor asks for confirmation only once the sheet has gone; Cancel asks nothing")
    func deleteFromEditor() async throws {
        let harness = try await TrackerHarness()
        let running = try await harness.loadSampleDay()
        defer { running.cancel() }
        let model = harness.model
        let row = try #require(model.rows.first { if case .entry = $0 { true } else { false } })
        guard case .entry(let entry) = row else { return }

        model.edit(row)
        #expect(model.editor?.canDelete == true)
        model.editor?.requestDelete()
        model.editor = nil
        #expect(model.pendingDeletion == nil, "no alert while the sheet is closing")
        model.editorDismissed()
        #expect(model.pendingDeletion == entry)

        model.pendingDeletion = nil
        model.edit(row)
        model.editor = nil
        model.editorDismissed()
        #expect(model.pendingDeletion == nil)

        model.presentNewEntry()
        #expect(model.editor?.canDelete == false)
    }

    @Test("The tiles count today, compare with yesterday and read the day's target")
    func tiles() async throws {
        let harness = try await TrackerHarness()
        let running = try await harness.loadSampleDay()
        defer { running.cancel() }
        let stats = harness.model.stats

        #expect(stats.logged == .minutes(215 + 42))
        #expect(stats.paceDelta == .minutes(257 - 120))
        #expect(stats.sessionCount == 3)
        #expect(stats.target == .hours(8))
        #expect(
            stats.logged
                == LoggedTime.today(
                    entries: try await harness.timerHarness.entries, session: harness.controls.session,
                    at: harness.model.now, calendar: scheduleCalendar))
    }

    @Test("A day change moves the log to the new day")
    func dayChange() async throws {
        let harness = try await TrackerHarness()
        let running = try await harness.loadSampleDay()
        defer { running.cancel() }

        harness.time.now = december(8, 15)
        harness.days.send()

        await eventually { harness.model.stats.sessionCount == 0 && harness.model.rows.isEmpty }
        await eventually { harness.model.stats.paceDelta != nil }
    }

    @Test("Deleting something already gone says so")
    func deleteFails() async throws {
        let harness = try await TrackerHarness()
        let ghost = ManualEntry.entry(
            title: "", startedAt: december(7, 9), endedAt: december(7, 10), tagIDs: [], notes: nil)

        await harness.model.delete(ghost)

        #expect(harness.model.failure?.hasPrefix("Couldn't delete") == true)
    }
}

@Suite("EntryEditor (spec tracker criteria 6–8)", .timeLimit(.minutes(1)))
@MainActor
struct EntryEditorViewModelTests {
    @Test("A second Save while the first is under way does nothing, so the entry is stored once")
    func saveTwice() async throws {
        let memory = InMemoryStores()
        let (stores, sessions) = memory.withHeldSession()
        let time = ManualTimeSource(december(7, 14, 7))
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        let editor = EntryEditorViewModel(
            mode: .newEntry,
            context: .init(stores: stores, timer: timer, time: time, calendar: scheduleCalendar, session: nil))

        // The first Save stops at its first read, so the second certainly arrives while it is under way.
        sessions.hold()
        let first = Task { await editor.save() }
        await eventually { sessions.waitingCount == 1 }
        #expect(await editor.save() == false)
        sessions.release()

        #expect(await first.value)
        #expect(editor.saveFailure == nil)
        let day = DateInterval(start: december(7), end: december(8))
        #expect(try await memory.entries.entries(overlapping: day).count == 1)
    }

    @Test("A new entry starts with the last half hour; each impossible one says why")
    func newEntry() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 14, 7)
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        await editor.load()

        #expect(editor.startedAt == december(7, 13, 35))
        #expect(editor.endedAt == december(7, 14, 5))
        #expect(editor.offeredTags == [harness.tag])
        editor.endedAt = december(7, 13)
        #expect(editor.problem == "The end must be after the start.")
        editor.endedAt = december(7, 15)
        #expect(editor.problem == "An entry can't end in the future.")
        #expect(await editor.save() == false)
        editor.startedAt = december(7, 9)
        editor.endedAt = december(7, 9)
        #expect(!editor.canSave)

        editor.endedAt = december(7, 10, 30)
        editor.title = "By hand"
        editor.notes = "  "
        editor.toggleTag(harness.tag.id)
        #expect(editor.activeDuration == .minutes(90))
        #expect(await editor.save())

        let entry = try #require(try await harness.timerHarness.entries.first)
        #expect(entry.activeDuration == .minutes(90))
        #expect(entry.tagIDs == [harness.tag.id])
        #expect(entry.notes == nil)
    }

    @Test("A new entry without a title gets the default one; a typed title and an edit stay as they are (schedule D24)")
    func defaultTitle() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 14)
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        await editor.load()
        editor.startedAt = december(7, 9)
        editor.endedAt = december(7, 10)
        editor.title = "  "
        #expect(await editor.save())
        var entry = try #require(try await harness.timerHarness.entries.first)
        #expect(entry.title == "Work")

        var custom = ScheduleDefaults.settings
        custom.defaultTitle = "Deep work"
        try await ScheduleRepository.save(custom, to: harness.stores.settings)
        harness.model.presentNewEntry()
        let second = try #require(harness.model.editor)
        await second.load()
        second.startedAt = december(7, 11)
        second.endedAt = december(7, 12)
        #expect(await second.save())
        let titles = try await harness.timerHarness.entries.map(\.title)
        #expect(titles == ["Work", "Deep work"])

        harness.model.edit(.entry(entry))
        let edit = try #require(harness.model.editor)
        await edit.load()
        edit.title = ""
        #expect(await edit.save())
        entry = try #require(try await harness.timerHarness.entries.first)
        #expect(entry.title == "")
    }

    @Test("Saving an entry over others cuts them back, and editing one makes room too (timeline D7)")
    func makesRoom() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 18)
        for (title, from, to) in [("Early", 8, 10), ("Inside", 10, 11), ("Around", 12, 16)] {
            try await harness.stores.entries.insert(
                TimeEntry(
                    title: title, startedAt: december(7, from), endedAt: december(7, to),
                    activeDuration: .hours(to - from)))
        }

        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        await editor.load()
        editor.title = "New"
        editor.startedAt = december(7, 9, 30)
        editor.endedAt = december(7, 13)
        #expect(await editor.save())

        let all = try await harness.timerHarness.entries
        #expect(all.map(\.title) == ["Early", "New", "Around"])
        #expect(all.map(\.startedAt) == [december(7, 8), december(7, 9, 30), december(7, 13)])
        #expect(all.map(\.activeDuration) == [.minutes(90), .minutes(210), .hours(3)])

        harness.model.edit(.entry(all[1]))
        let edit = try #require(harness.model.editor)
        await edit.load()
        edit.startedAt = december(7, 8, 30)
        #expect(await edit.save())
        let after = try await harness.timerHarness.entries
        #expect(after.map(\.title) == ["Early", "New", "Around"])
        #expect(after.map(\.endedAt) == [december(7, 8, 30), december(7, 13), december(7, 16)])
    }

    @Test("An open editor is not replaced, and no picker opens over it")
    func oneSheet() async throws {
        let harness = try await TrackerHarness()
        harness.model.presentTagPicker()
        #expect(harness.model.isPickingTags)
        harness.model.isPickingTags = false
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        editor.title = "Typed"

        harness.model.presentNewEntry()
        harness.model.presentTagPicker()

        #expect(harness.model.editor === editor)
        #expect(!harness.model.isPickingTags)
    }

    @Test("Moving the start clips a pause; adding one takes its length off; overlaps are refused")
    func editEntry() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 18)
        let pause = Pause(startedAt: december(7, 10), endedAt: december(7, 10, 30), kind: .idle)
        let stored = ManualEntry.entry(
            title: "Work", startedAt: december(7, 9), endedAt: december(7, 12), tagIDs: [], notes: "n",
            pauses: [pause])
        try await harness.stores.entries.insert(stored)

        harness.model.edit(.entry(stored))
        let editor = try #require(harness.model.editor)
        #expect(editor.activeDuration == .minutes(150))
        editor.startedAt = december(7, 10, 15)
        #expect(editor.activeDuration == .minutes(105 - 15 + 0))
        editor.startedAt = december(7, 9)
        #expect(editor.activeDuration == .minutes(150))

        editor.addPause()
        #expect(editor.pauses.count == 2)
        #expect(editor.activeDuration == .minutes(145))
        editor.pauses[1].startedAt = december(7, 10, 10)
        editor.pauses[1].endedAt = december(7, 10, 20)
        #expect(editor.problem == "Pauses can't overlap.")
        editor.pauses[1].startedAt = december(7, 13)
        editor.pauses[1].endedAt = december(7, 13, 5)
        #expect(editor.problem == "A pause must lie inside the entry.")
        editor.removePause(editor.pauses[1].id)
        editor.removePause(pause.id)
        #expect(editor.activeDuration == .minutes(180))
        #expect(try await harness.timerHarness.entries == [stored])

        #expect(await editor.save())
        let saved = try #require(try await harness.timerHarness.entries.first)
        #expect(saved.activeDuration == .minutes(180))
        #expect(saved.pauses.isEmpty)
        #expect(saved.notes == "n")
    }

    @Test("A lunch deduction survives an edit of the title")
    func deductionKept() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 18)
        var stored = ManualEntry.entry(
            title: "Long", startedAt: december(7, 9), endedAt: december(7, 15), tagIDs: [], notes: nil)
        stored.activeDuration = .minutes(315)
        try await harness.stores.entries.insert(stored)
        harness.model.edit(.entry(stored))
        let editor = try #require(harness.model.editor)

        editor.title = "Renamed"
        #expect(await editor.save())

        #expect(try await harness.timerHarness.entries.first?.activeDuration == .minutes(315))
    }

    @Test("The current session gets draft and pause edits together, and nothing once it has ended")
    func session() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 9)
        await harness.controls.start()
        harness.time.now = december(7, 12)
        let session = try #require(harness.controls.session)

        harness.model.edit(.session(session))
        let editor = try #require(harness.model.editor)
        #expect(!editor.canEditTimes, "a session has no end to edit")
        editor.title = "Renamed"
        editor.notes = "why"
        editor.addPause()
        #expect(editor.activeDuration == .minutes(175))
        #expect(await editor.save())
        let edited = try #require(try await harness.timerHarness.session)
        #expect(edited.title == "Renamed")
        #expect(edited.notes == "why")
        #expect(edited.pauses.count == 1)

        harness.model.edit(.session(edited))
        let second = try #require(harness.model.editor)
        second.pauses[0].endedAt = second.pauses[0].endedAt.addingTimeInterval(60)
        _ = try await harness.timerHarness.timer.start(SessionDraft(title: "Next"))
        second.title = "Too late"

        #expect(await second.save() == false)
        #expect(second.saveFailure == "This session has already ended.")
        #expect(try await harness.timerHarness.session?.title == "Next")
    }
}
