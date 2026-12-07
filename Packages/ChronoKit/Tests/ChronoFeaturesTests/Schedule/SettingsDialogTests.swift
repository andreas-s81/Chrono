import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")
private let british = Locale(identifier: "en_GB")

@Suite("Workweek Schedule dialog (spec schedule D32, criteria 2–3)")
@MainActor
struct WorkweekEditorTests {
    @Test("The dialog edits a copy; Cancel stores nothing, Apply stores it in one write")
    func copyAndApply() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        model.configureWorkweek()
        let editor = try #require(model.workweekEditor)

        editor.value.weeklyTarget = .minutes(2_250)
        #expect(editor.footer(locale: english) == "5 days · 7.5h/day avg")
        #expect(model.settings.weeklyTarget == .hours(40))
        #expect(try await harness.storedSettings == nil)

        #expect(await editor.apply())
        #expect(try await harness.storedSettings?.weeklyTarget == .minutes(2_250))
        #expect(model.settings.weeklyTarget == .minutes(2_250))

        model.configureWorkweek()
        let cancelled = try #require(model.workweekEditor)
        cancelled.value.weeklyTarget = .hours(45)
        model.workweekEditor = nil
        #expect(try await harness.storedSettings?.weeklyTarget == .minutes(2_250))
    }

    @Test("Apply writes only the workweek: a setting changed while the dialog was open survives")
    func applyKeepsOtherChanges() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        model.configureWorkweek()
        let editor = try #require(model.workweekEditor)
        editor.value.setActive(.saturday, true)

        await model.apply { $0.automation.idleThreshold = .fifteen }
        #expect(await editor.apply())

        let stored = try #require(try await harness.storedSettings)
        #expect(stored.automation.idleThreshold == .fifteen)
        #expect(stored.activeDays.contains(.saturday))
    }

    @Test("Flexible days must add up before Apply (criterion 3)")
    func flexible() async throws {
        let model = ScheduleHarness().model
        model.configureWorkweek()
        let editor = try #require(model.workweekEditor)
        editor.value.setFlexible(true, firstWeekday: 2)
        for day in [Weekday.monday, .tuesday, .wednesday, .thursday] { editor.value.setHours(.hours(9), for: day) }
        editor.value.setHours(.hours(3), for: .friday)

        #expect(editor.footer(locale: english) == "39.0 of 40.0 h · 1.0 h left")
        #expect(!editor.canApply)
        #expect(await editor.apply() == false)
        editor.value.setHours(.hours(5), for: .friday)
        #expect(editor.footer(locale: english) == "41.0 of 40.0 h · 1.0 h over")
        editor.value.setHours(.hours(4), for: .friday)
        #expect(editor.canApply)
        #expect(editor.footer(locale: english) == "5 days · 8.0h/day avg")
    }

    @Test("A core window that leaves out the lunch start names the conflict and refuses Apply")
    func lunchConflict() async throws {
        let model = ScheduleHarness().model
        model.configureWorkweek()
        let editor = try #require(model.workweekEditor)

        editor.value.coreWindow = CoreWindow(start: TimeOfDay(hour: 13), end: TimeOfDay(hour: 17, minute: 30))

        #expect(editor.issue == .lunchStartOutOfRange)
        #expect(!editor.canApply)
        #expect(
            editor.footer(locale: british)
                == "Lunch at 12:00 falls outside this core window. Move it under Breaks › Lunch Deduction first.")
        editor.value.setActive(.monday, false)
        editor.value.activeDays = []
        #expect(editor.footer(locale: english) == "Choose at least one working day.")
    }

    @Test("A failed Apply keeps the dialog's copy and says why")
    func failure() async throws {
        let fakes = InMemoryStores()
        let model = ScheduleHarness(
            stores: Stores(
                tags: fakes.tags, entries: fakes.entries, activeSession: fakes.activeSession,
                settings: FailingSettingsStore(failsReads: false), targetOverrides: fakes.targetOverrides,
                holidays: fakes.holidays, daysOff: fakes.daysOff)
        ).model
        model.configureWorkweek()
        let editor = try #require(model.workweekEditor)
        editor.value.weeklyTarget = .hours(35)

        #expect(await editor.apply() == false)

        #expect(editor.failure?.hasPrefix("Your changes are still here.") == true)
        #expect(editor.value.weeklyTarget == .hours(35))
        #expect(model.settings.weeklyTarget == .hours(40))
    }
}

@Suite("Lunch Deduction dialog (spec schedule D33, D34, criterion 8)")
@MainActor
struct LunchEditorTests {
    @Test("The defaults: on, 5.0h, 45m, Ask first, 12:00; chips are the presets")
    func defaults() async throws {
        let model = ScheduleHarness().model
        model.configureLunch()
        let editor = try #require(model.lunchEditor)

        #expect(editor.rule == ScheduleDefaults.settings.automation.lunch)
        #expect(editor.thresholds == [.hours(4), .hours(5), .hours(6)])
        #expect(editor.deductions == [.minutes(30), .minutes(45), .minutes(60)])
        #expect(editor.info(locale: english) == "Skipped when the session already has a pause of 45m or longer.")
        editor.rule.mode = .automatic
        #expect(
            editor.info(locale: english)
                == "Deducted when you log a session, unless it already has a pause of 45m or longer.")
    }

    @Test("Cancel stores nothing; Apply stores the rule in one write and the row says so")
    func apply() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        model.configureLunch()
        let editor = try #require(model.lunchEditor)
        editor.rule.threshold = .hours(6)
        editor.rule.deduction = .minutes(30)
        model.lunchEditor = nil
        #expect(try await harness.storedSettings == nil)

        model.configureLunch()
        let second = try #require(model.lunchEditor)
        second.rule.threshold = .hours(6)
        second.rule.deduction = .minutes(30)
        second.rule.mode = .automatic
        #expect(await second.apply())

        let lunch = try #require(try await harness.storedSettings?.automation.lunch)
        #expect(lunch.threshold == .hours(6) && lunch.deduction == .minutes(30) && lunch.mode == .automatic)
        #expect(
            ScheduleStrings.lunchSummary(lunch, isOn: true, locale: english)
                == "Deduct 30m after 6.0 continuous hours · automatic")
        #expect(ScheduleStrings.lunchSummary(lunch, isOn: false, locale: english) == "Off")
    }

    @Test("A stored value that is no preset shows as one more chip")
    func offPresetChip() async throws {
        let model = ScheduleHarness().model
        await model.apply {
            $0.automation.lunch.threshold = .minutes(330)
            $0.automation.lunch.deduction = .minutes(50)
        }
        model.configureLunch()
        let editor = try #require(model.lunchEditor)

        #expect(editor.thresholds == [.hours(4), .hours(5), .minutes(330), .hours(6)])
        #expect(editor.deductions == [.minutes(30), .minutes(45), .minutes(50), .minutes(60)])
        editor.rule.threshold = .hours(4)
        #expect(editor.thresholds.contains(.minutes(330)), "the chip stays while the dialog is open")
    }

    @Test("A lunch start outside the core window refuses Apply; with the switch off it is not judged")
    func startOutsideWindow() async throws {
        let model = ScheduleHarness().model
        model.configureLunch()
        let editor = try #require(model.lunchEditor)

        editor.rule.start = TimeOfDay(hour: 18)
        #expect(editor.issue == .lunchStartOutOfRange)
        #expect(!editor.canApply)
        #expect(editor.info(locale: english) == "The lunch break must lie inside the core window.")

        editor.rule.isEnabled = false
        #expect(editor.canApply)
    }
}
