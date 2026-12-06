import ChronoCore
import Foundation
import Synchronization
import Testing

@testable import ChronoFeatures

@Suite("StatusLabel (spec menu-bar criterion 1)", .timeLimit(.minutes(1)))
@MainActor
struct StatusLabelViewModelTests {
    @Test("Ready when idle, a clock that ticks while running, frozen when paused; sleeps only while running")
    func states() async throws {
        let stores = InMemoryStores().stores
        let time = ManualTimeSource(december(7, 9))
        let alarm = Alarm()
        let model = StatusLabelViewModel(
            stores: stores, time: time, locale: Locale(identifier: "en_US"), sleep: alarm.sleep)
        var shown: [String] = []
        model.onChange = { shown.append($0.title) }
        let running = Task { await model.run() }
        defer {
            running.cancel()
            alarm.ring()
        }
        #expect(shown == ["Ready"])
        #expect(model.label.accessibility == "Chrono, ready")
        #expect(alarm.requested.isEmpty)

        let timer = TimerService(activeSession: stores.activeSession, time: time)
        _ = try await timer.start(SessionDraft(title: ""))
        await eventually { alarm.requested == [.seconds(1)] }
        #expect(model.label.title == "00:00:00")
        #expect(model.label.symbol == "timer")

        time.now = december(7, 9).addingTimeInterval(1)
        alarm.ring()
        await eventually { model.label.title == "00:00:01" }
        await eventually { alarm.requested.count == 2 }

        time.now = december(7, 10, 42).addingTimeInterval(1)
        _ = try await timer.pause()
        await eventually { model.label.symbol == "pause.circle" }
        #expect(model.label.title == "01:42:01")
        #expect(model.label.accessibility == "Chrono, paused, 1h 42m")
        let sleeps = alarm.requested.count
        alarm.ring()
        time.now = december(7, 11)
        alarm.ring()
        #expect(alarm.requested.count == sleeps)
        #expect(model.label.title == "01:42:01")

        try await timer.discard()
        await eventually { model.label.title == "Ready" }
        #expect(shown.first == "Ready")
        #expect(shown.last == "Ready")
    }

    @Test("A failed observation is followed again after a pause, and the label catches up")
    func resubscribes() async throws {
        let (stores, flaky) = InMemoryStores().withFlakySession()
        let time = ManualTimeSource(december(7, 9))
        let alarm = Alarm()
        let model = StatusLabelViewModel(
            stores: stores, time: time, locale: Locale(identifier: "en_US"), sleep: alarm.sleep)
        let running = Task { await model.run() }
        defer {
            running.cancel()
            alarm.ring()
        }
        await eventually { alarm.requested == [Resubscription.retryDelay] }
        alarm.ring()
        await eventually { flaky.observationCount == 2 }
        _ = try await TimerService(activeSession: stores.activeSession, time: time).start(SessionDraft(title: ""))
        await eventually { model.label.title == "00:00:00" }
    }
}

@Suite("QuickStart (spec menu-bar criterion 7)", .timeLimit(.minutes(1)))
@MainActor
struct QuickStartViewModelTests {
    private final class Presses {
        var count = 0
    }

    private let settings = InMemoryStores().stores.settings
    private let registrar = FakeHotKeyRegistrar()
    private let presses = Presses()

    private func model() -> QuickStartViewModel {
        QuickStartViewModel(settings: settings, registrar: registrar) { [presses] in presses.count += 1 }
    }

    @Test("⌥Space without a saved choice; the shortcut runs the action")
    func standard() async {
        let model = model()

        await model.load()
        registrar.press()

        #expect(model.choice == .optionSpace)
        #expect(model.keycap == "⌥Space")
        #expect(registrar.choices == [.optionSpace])
        #expect(presses.count == 1)
        #expect(model.failure == nil)
    }

    @Test("A choice applies at once and is remembered; Off registers nothing and has no keycap")
    func choose() async throws {
        let model = model()
        await model.load()

        await model.choose(.controlShiftSpace)
        await model.choose(.controlShiftSpace)
        #expect(registrar.choices == [.optionSpace, .controlShiftSpace])
        #expect(model.keycap == "⌃⇧Space")
        #expect(try await settings.value(HotKeyChoice.self, for: .menuBarHotKey) == .controlShiftSpace)

        await model.choose(.off)
        registrar.press()
        #expect(model.keycap == nil)
        #expect(presses.count == 0)

        let next = self.model()
        await next.load()
        #expect(next.choice == .off)
        #expect(MenuBarStrings.keycap(.optionShiftSpace) == "⌥⇧Space")
        #expect(MenuBarStrings.keycap(.controlOptionCommandSpace) == "⌃⌥⌘Space")
    }

    @Test("A refused registration is shown; an unreadable stored value stays and means ⌥Space")
    func failures() async throws {
        try await settings.setValue("nonsense", for: .menuBarHotKey)
        registrar.succeeds = false
        let model = model()

        await model.load()

        #expect(model.choice == .optionSpace)
        #expect(model.failure == "macOS didn't accept this shortcut. Choose another.")
        #expect(try await settings.value(String.self, for: .menuBarHotKey) == "nonsense")
        registrar.succeeds = true
        await model.choose(.optionShiftSpace)
        #expect(model.failure == nil)
    }

    @Test("A choice that can't be saved still applies, and says so")
    func saveFails() async {
        let failing = FailingSettingsStore()
        let model = QuickStartViewModel(settings: failing, registrar: registrar) {}

        await model.choose(.controlShiftSpace)

        #expect(model.choice == .controlShiftSpace)
        #expect(model.failure?.hasPrefix("Couldn't save the shortcut") == true)
    }

    @Test("Saving the shortcut leaves the schedule screen's draft and Save button as they were (D3)")
    func scheduleUntouched() async throws {
        let schedule = ScheduleHarness()
        let following = Task { await schedule.model.run() }
        defer { following.cancel() }
        let model = QuickStartViewModel(settings: schedule.stores.settings, registrar: registrar) {}

        await model.choose(.controlShiftSpace)
        try await Task.sleep(for: .milliseconds(50))
        #expect(!schedule.model.hasUnsavedChanges)
        #expect(!schedule.model.canSave)

        schedule.model.draft.weeklyTarget = .minutes(2_250)
        await model.choose(.optionShiftSpace)
        try await Task.sleep(for: .milliseconds(50))
        #expect(schedule.model.draft.weeklyTarget == .minutes(2_250))
        #expect(schedule.model.canSave)
    }
}
