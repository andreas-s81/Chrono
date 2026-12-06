import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("Tracker commands (spec tracker criteria 6, 10)", .timeLimit(.minutes(1)))
@MainActor
struct TrackerCommandsTests {
    @MainActor
    private struct Rig {
        let harness: TrackerHarness
        let shell: RootViewModel
        let defaults: ScratchDefaults

        init() async throws {
            harness = try await TrackerHarness()
            defaults = try ScratchDefaults()
            shell = RootViewModel(settings: harness.stores.settings, defaults: defaults.defaults)
            TrackerCommands.register(on: shell, screen: harness.model)
        }
    }

    @Test("Titles and enabled states follow the timer, on whatever screen")
    func titles() async throws {
        let rig = try await Rig()
        let shell = rig.shell
        let controls = rig.harness.controls
        shell.select(.timeline)
        #expect(shell.title(for: .toggleTimer) == "Start Timer")
        #expect(shell.isEnabled(.toggleTimer))
        #expect(!shell.isEnabled(.commitTimer))

        shell.perform(.toggleTimer)
        await eventually { controls.state == .running }
        #expect(shell.title(for: .toggleTimer) == "Pause Timer")
        #expect(shell.isEnabled(.commitTimer))

        rig.harness.time.now = december(7, 9)
        await controls.toggle()
        #expect(shell.title(for: .toggleTimer) == "Resume Timer")
        #expect(shell.isEnabled(.commitTimer))

        shell.perform(.commitTimer)
        await eventually { controls.state == .idle }
        #expect(shell.title(for: .toggleTimer) == "Start Timer")
        #expect(!shell.isEnabled(.commitTimer))
    }

    @Test("⌘N and ⌥T go to the tracker and open the sheet and the picker")
    func navigation() async throws {
        let rig = try await Rig()
        let shell = rig.shell
        let screen = rig.harness.model
        shell.select(.timeline)

        shell.perform(.focusTagInput)
        #expect(shell.selectedRoute == .tracker)
        #expect(screen.isPickingTags)
        screen.isPickingTags = false

        shell.select(.timeline)
        shell.perform(.newEntry)
        #expect(shell.selectedRoute == .tracker)
        #expect(screen.editor?.mode == .newEntry)
    }

    @Test("⌘↩ does nothing while the editor sheet is open")
    func commitUnderSheet() async throws {
        let rig = try await Rig()
        let controls = rig.harness.controls
        await controls.start()
        rig.harness.time.now = december(7, 9)
        rig.harness.model.presentNewEntry()

        rig.shell.perform(.commitTimer)
        await controls.toggle()

        #expect(controls.state == .paused)
        #expect(controls.question == nil)
        #expect(try await rig.harness.timerHarness.entries.isEmpty)
    }

    @Test("With an editor open on another screen, ⌘N, ⌥T and ⌘↩ change nothing (spec timeline D21)")
    func otherEditor() async throws {
        let rig = try await Rig()
        let screen = rig.harness.model
        let controls = rig.harness.controls
        let timeline = TimelineViewModel(
            stores: rig.harness.stores, controls: controls,
            targets: DailyTargetService(stores: rig.harness.stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar, defaults: rig.defaults.defaults)
        screen.otherEditorIsOpen = { timeline.isEditorOpen }
        await controls.start()
        rig.harness.time.now = december(7, 9)
        rig.shell.select(.timeline)
        timeline.presentNewEntry()
        timeline.editor?.title = "Typed"

        rig.shell.perform(.newEntry)
        rig.shell.perform(.focusTagInput)
        rig.shell.perform(.commitTimer)
        await controls.toggle()

        #expect(rig.shell.selectedRoute == .timeline)
        #expect(screen.editor == nil && !screen.isPickingTags)
        #expect(controls.question == nil)
        #expect(controls.state == .paused)
        #expect(timeline.editor?.title == "Typed")
        timeline.editor = nil
        rig.shell.perform(.newEntry)
        #expect(screen.editor != nil)
    }

    @Test("Navigation for ⌘N waits only for another screen's sheet, not the tracker's own")
    func ownEditor() async throws {
        let rig = try await Rig()
        let screen = rig.harness.model
        screen.presentNewEntry()
        screen.editor?.title = "Typed"
        rig.shell.select(.timeline)

        rig.shell.perform(.newEntry)

        #expect(rig.shell.selectedRoute == .tracker)
        #expect(screen.editor?.title == "Typed")
    }

    @Test("Only the plain timer toggle leaves a closed window closed")
    func windows() {
        #expect(!ShellAction.toggleTimer.showsWindow)
        #expect(ShellAction.allCases.filter { !$0.showsWindow } == [.toggleTimer])
    }
}

@Suite("TagChoices (spec tracker D6)")
struct TagChoicesTests {
    private static let tags = ["alpha", "beta", "gamma", "delta", "epsilon", "zeta"].enumerated().map {
        ChronoCore.Tag(name: $0.element, colorHex: "#ff6b35", sortOrder: $0.offset)
    }
    private static var archived: ChronoCore.Tag {
        var tag = ChronoCore.Tag(name: "old", colorHex: "#ff6b35", sortOrder: 9)
        tag.isArchived = true
        return tag
    }

    @Test("Chosen tags lead; others fill up to five; archived ones show only when chosen")
    func chips() {
        let old = Self.archived
        let all = Self.tags + [old]

        #expect(TagChoices.chips(tags: all, chosen: []).map(\.name) == ["alpha", "beta", "gamma", "delta", "epsilon"])
        #expect(
            TagChoices.chips(tags: all, chosen: [old.id, Self.tags[5].id]).map(\.name)
                == ["old", "zeta", "alpha", "beta", "gamma"])
        #expect(TagChoices.chips(tags: all, chosen: Self.tags.map(\.id)).count == 6)
    }

    @Test("The picker matches by name, ignoring case and archived tags")
    func matches() {
        let all = Self.tags + [Self.archived]

        #expect(TagChoices.matches(tags: all, query: " ").count == 6)
        #expect(TagChoices.matches(tags: all, query: "TA").map(\.name) == ["beta", "delta", "zeta"])
        #expect(TagChoices.matches(tags: all, query: "old").isEmpty)
    }
}
