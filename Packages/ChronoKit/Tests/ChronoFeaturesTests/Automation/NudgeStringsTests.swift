import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("Nudge strings (spec automation D3, D5, D10)")
struct NudgeStringsTests {
    private let wording = AutomationNotifications.wording(locale: Locale(identifier: "en_US"))

    @Test("The morning nudge asks to start, with Start and Not Today")
    func morning() {
        #expect(wording.morning.title == "Good morning")
        #expect(wording.morning.body == "Nothing is being tracked yet. Start tracking?")
        #expect(wording.morningStart == "Start")
        #expect(wording.morningNotToday == "Not Today")
    }

    @Test("The evening nudge names the session and its active time; an untitled one is 'Your session'")
    func evening() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let nudge = PlannedNudge(session: start, fireAt: start, title: "Review", activeAtFire: .hours(8) + .minutes(12))
        #expect(wording.evening(nudge).title == "Still tracking")
        #expect(wording.evening(nudge).body == "“Review” has run 8h 12m. Stop now?")
        let untitled = PlannedNudge(session: start, fireAt: start, title: "", activeAtFire: .hours(9))
        #expect(wording.evening(untitled).body.hasPrefix("“Your session” has run 9h"))
        #expect(wording.eveningStop == "Stop")
        #expect(wording.eveningKeepRunning == "Keep Running")
    }

    @Test("Intents say what they did")
    func dialogs() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let session = ActiveSession(title: "Review", firstStartedAt: start)
        #expect(AutomationNotifications.dialog(for: .done(session)) == "Tracking “Review”.")
        #expect(
            AutomationNotifications.dialog(for: .done(ActiveSession(title: "", firstStartedAt: start)))
                == "Tracking “Your session”.")
        #expect(AutomationNotifications.dialog(for: .done(nil)) == "Logged the session.")
        #expect(
            AutomationNotifications.dialog(for: .askedAboutLunch(endingAt: nil))
                == "Chrono is asking about the lunch deduction in the menu bar.")
        #expect(AutomationNotifications.nothingTracked == "Nothing is being tracked.")
        #expect(AutomationNotifications.name("") == "Your session")
    }

    @Test("Refused commands say why")
    func refused() {
        #expect(wording.refused(.url(.wrongScheme)).body == "The link isn't a Chrono link.")
        #expect(wording.refused(.url(.unknownCommand("discard"))).body == "Chrono has no command called “discard”.")
        #expect(wording.refused(.url(.titleTooLong)).body == "The title is longer than 500 characters.")
        #expect(wording.refused(.command(.unknownTag("dev"))).body == "No tag is called “dev”.")
        #expect(AutomationNotifications.reason(.timer(.notRunning)) == "The timer isn't running.")
        #expect(wording.refused(.url(.titleTooLong)).title == "Chrono didn't run that command")
    }
}
