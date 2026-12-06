import AppKit
import Testing

@testable import ChronoSystem

@Suite("PanelPlacement (spec menu-bar D1)")
struct PanelPlacementTests {
    private let screen = CGRect(x: 0, y: 0, width: 1_000, height: 800)
    private let size = CGSize(width: 300, height: 200)

    private func origin(itemAt x: CGFloat) -> CGPoint {
        PanelPlacement.origin(
            under: CGRect(x: x, y: 800, width: 60, height: 24), size: size, within: screen, gap: 4)
    }

    @Test("Centred under the item, and pushed in from either edge")
    func placement() {
        #expect(origin(itemAt: 470) == CGPoint(x: 350, y: 596))
        #expect(origin(itemAt: 940).x == 696)
        #expect(origin(itemAt: 0).x == 4)
    }

    @Test("A panel taller or wider than the screen stays at its edge")
    func tooLarge() {
        let origin = PanelPlacement.origin(
            under: CGRect(x: 10, y: 100, width: 60, height: 24), size: CGSize(width: 2_000, height: 900),
            within: screen, gap: 4)
        #expect(origin == CGPoint(x: 4, y: 0))
    }
}

@Suite("ChronoPanel (spec menu-bar D17)")
@MainActor
struct ChronoPanelTests {
    @Test("It takes the keyboard without activating the app, and Esc is reported")
    func configuration() {
        let panel = ChronoPanel()
        var cancelled = 0
        panel.onCancel = { cancelled += 1 }

        panel.cancelOperation(nil)

        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.canBecomeKey)
        #expect(!panel.hidesOnDeactivate)
        #expect(!panel.isReleasedWhenClosed)
        #expect(cancelled == 1)
    }
}
