import Carbon.HIToolbox
import ChronoCore
import CoreGraphics
import Testing
import UserNotifications

@testable import ChronoSystem

/// The small rules inside the macOS adapters, which otherwise run only in the app.
@Suite("ChronoSystem rules (spec menu-bar D1, D2; schedule reminders)")
struct SystemRulesTests {
    @Test("Each shortcut choice maps to its Carbon modifiers; Off registers nothing")
    func hotKeyModifiers() {
        #expect(CarbonHotKeyRegistrar.modifiers(of: .optionSpace) == optionKey)
        #expect(CarbonHotKeyRegistrar.modifiers(of: .optionShiftSpace) == optionKey | shiftKey)
        #expect(CarbonHotKeyRegistrar.modifiers(of: .controlShiftSpace) == controlKey | shiftKey)
        #expect(CarbonHotKeyRegistrar.modifiers(of: .controlOptionCommandSpace) == controlKey | optionKey | cmdKey)
        #expect(CarbonHotKeyRegistrar.modifiers(of: .off) == nil)
    }

    @Test("Only Chrono's own hot key id is handled")
    func ownHotKey() {
        let own = CarbonHotKeyRegistrar.hotKeyID
        #expect(CarbonHotKeyRegistrar.isOwnHotKey(own))
        #expect(!CarbonHotKeyRegistrar.isOwnHotKey(EventHotKeyID(signature: own.signature, id: own.id + 1)))
        #expect(!CarbonHotKeyRegistrar.isOwnHotKey(EventHotKeyID(signature: 0x4F54_4852, id: own.id)))
    }

    @Test("Notification permission: undecided, denied, and everything that delivers counts as authorized")
    func authorization() {
        #expect(SystemNotificationClient.authorization(of: .notDetermined) == .notDetermined)
        #expect(SystemNotificationClient.authorization(of: .denied) == .denied)
        #expect(SystemNotificationClient.authorization(of: .authorized) == .authorized)
        #expect(SystemNotificationClient.authorization(of: .provisional) == .authorized)
    }

    @Test("The panel closes when it loses the keyboard, except when the click is on its status item")
    func closesOnResign() {
        let item = CGRect(x: 100, y: 800, width: 60, height: 24)
        #expect(PanelPlacement.closesOnResign(anchor: item, mouse: CGPoint(x: 500, y: 400)))
        #expect(!PanelPlacement.closesOnResign(anchor: item, mouse: CGPoint(x: 120, y: 810)))
        #expect(PanelPlacement.closesOnResign(anchor: nil, mouse: CGPoint(x: 120, y: 810)))
    }
}
