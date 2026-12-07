import ChronoCore
import Testing

@testable import ChronoFeatures

private struct Refused: Error {}

@Suite("Launch at Login (spec menu-bar D18)")
@MainActor
struct LoginItemViewModelTests {
    @Test("Off by default; on registers and off unregisters")
    func switching() {
        let item = FakeLoginItem()
        let model = LoginItemViewModel(item: item)
        #expect(!model.isOn)

        model.setEnabled(true)
        #expect(item.current == .enabled)
        #expect(model.isOn)
        model.setEnabled(false)
        #expect(item.current == .disabled)
        #expect(!model.isOn)
    }

    @Test("A refusal says why and the switch shows the real status")
    func failure() {
        let item = FakeLoginItem()
        item.failure = Refused()
        let model = LoginItemViewModel(item: item)

        model.setEnabled(true)

        #expect(!model.isOn)
        #expect(model.failure?.hasPrefix("Couldn't change Launch at Login") == true)
        item.failure = nil
        model.setEnabled(true)
        #expect(model.failure == nil)
    }

    @Test("Removed in System Settings, it reads off when Chrono comes back; approval needed offers System Settings")
    func followsTheSystem() {
        let item = FakeLoginItem(status: .enabled)
        let model = LoginItemViewModel(item: item)
        #expect(model.isOn)

        item.current = .disabled
        model.refresh()
        #expect(!model.isOn)

        item.current = .requiresApproval
        model.refresh()
        #expect(model.isOn && model.needsApproval)
        model.openSystemSettings()
        #expect(item.openedSystemSettings == 1)

        item.current = .unavailable
        model.refresh()
        #expect(!model.isAvailable)
    }
}
