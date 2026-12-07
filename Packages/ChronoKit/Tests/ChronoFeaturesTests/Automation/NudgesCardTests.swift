import ChronoCore
import ChronoDesign
import Foundation
import SwiftUI
import Testing

@testable import ChronoFeatures

@MainActor
private struct CardRig {
    let stores = InMemoryStores().stores
    let reminders: FakeReminderCenter
    let access: NotificationAccess
    let model: NudgesCardViewModel

    init(authorization: ReminderAuthorization = .notDetermined, grants: Bool = true) {
        reminders = FakeReminderCenter(authorization: authorization, grantsOnRequest: grants)
        access = NotificationAccess(center: reminders)
        model = NudgesCardViewModel(store: stores.settings, access: access)
    }

    func stored() async throws -> NudgeSettings? {
        try await stores.settings.value(NudgeSettings.self, for: .automationNudges)
    }
}

@Suite("Nudges card (spec automation D4, D13)", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct NudgesCardTests {
    @Test("Both switches start on; a switch saves at once")
    func toggles() async throws {
        let rig = CardRig(authorization: .authorized)
        await rig.model.load()
        #expect(rig.model.settings == .defaults)
        await rig.model.setMorning(false)
        #expect(try await rig.stored() == NudgeSettings(morning: false, evening: true))
        await rig.model.setEvening(false)
        #expect(try await rig.stored() == NudgeSettings(morning: false, evening: false))
        #expect(rig.reminders.requestCount == 0)
    }

    @Test("Turning a switch on asks for notifications through the shared permission, once")
    func permission() async throws {
        let rig = CardRig()
        try await rig.stores.settings.setValue(NudgeSettings(morning: false, evening: false), for: .automationNudges)
        await rig.model.load()
        #expect(rig.reminders.requestCount == 0, "never at launch")
        var updates = await rig.access.updates().makeAsyncIterator()
        await rig.model.setEvening(true)
        #expect(rig.reminders.requestCount == 1)
        #expect(rig.model.authorization == .authorized)
        #expect(await updates.next() == .authorized, "the automations hear of it")
        await rig.model.setMorning(true)
        #expect(rig.reminders.requestCount == 1)
    }

    @Test("Permission given elsewhere, or in System Settings, reaches the card")
    func followsElsewhere() async throws {
        let rig = CardRig(authorization: .denied)
        let following = Task { await rig.model.run() }
        defer { following.cancel() }
        await eventually { rig.model.showsPermissionRow }
        rig.reminders.setAuthorization(.authorized)
        await rig.access.refresh()
        await eventually { !rig.model.showsPermissionRow }
        #expect(rig.model.authorization == .authorized)
    }

    @Test("Refused notifications show the row while a nudge is on")
    func denied() async throws {
        let rig = CardRig(grants: false)
        await rig.model.load()
        await rig.model.setMorning(false)
        await rig.model.setMorning(true)
        #expect(rig.model.authorization == .denied)
        #expect(rig.model.showsPermissionRow)
        await rig.model.setMorning(false)
        await rig.model.setEvening(false)
        #expect(!rig.model.showsPermissionRow)
    }

    @Test("An unreadable value means both on and stays stored until a switch changes")
    func unreadable() async throws {
        let rig = CardRig(authorization: .authorized)
        try await rig.stores.settings.setValue("broken", for: .automationNudges)
        await rig.model.load()
        #expect(rig.model.settings == .defaults)
        await #expect(throws: PersistenceError.self) { try await rig.stored() }
        await rig.model.setEvening(false)
        #expect(try await rig.stored() == NudgeSettings(morning: true, evening: false))
    }

    @Test("The card, and with notifications off", arguments: ThemeID.allCases)
    func rendering(theme: ThemeID) async throws {
        let rig = CardRig(authorization: .denied)
        await rig.model.load()
        let chronoTheme = ChronoTheme.theme(for: theme)
        let card = NudgesCard(model: rig.model).chronoTheme(chronoTheme).frame(width: 340)
        let size = Offscreen.draw(card)
        #expect(size.width > 0 && size.height > 0)
        try Offscreen.writeGalleryPNG(card, named: "automation-nudges-\(theme.rawValue)", size: size)
    }
}
