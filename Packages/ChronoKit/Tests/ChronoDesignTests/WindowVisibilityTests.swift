import AppKit
import Testing

@testable import ChronoDesign

/// Whether a window is on screen decides if a looping animation runs (NFR QA2).
@Suite("Window visibility", .timeLimit(.minutes(1)))
@MainActor
struct WindowVisibilityTests {
    @MainActor
    private final class Rig {
        var onScreen = true
        var reports: [Bool] = []
        let window: NSWindow

        init() {
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered,
                defer: true)
            window.isReleasedWhenClosed = false
        }

        func view() -> WindowVisibilityView {
            WindowVisibilityView(
                isOnScreen: { [unowned self] _ in onScreen }, onChange: { [unowned self] in reports.append($0) })
        }

        func occlusionChanged(in window: NSWindow) {
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
    }

    /// For the steps that must change nothing: there is no signal to wait for, so give a report time to arrive.
    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(50))
    }

    /// For the steps that report: waits for the report, up to a hang guard.
    private func reported(_ expected: [Bool], in rig: Rig) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while rig.reports != expected, ContinuousClock.now < deadline { await Task.yield() }
    }

    @Test("Reports on joining a window, on each occlusion change of that window, and false on leaving it")
    func reports() async throws {
        let rig = Rig()
        let other = NSWindow()
        other.isReleasedWhenClosed = false
        let view = rig.view()

        rig.window.contentView?.addSubview(view)
        try await reported([true], in: rig)
        #expect(rig.reports == [true])

        rig.onScreen = false
        rig.occlusionChanged(in: other)
        try await settle()
        #expect(rig.reports == [true])
        rig.occlusionChanged(in: rig.window)
        try await reported([true, false], in: rig)
        #expect(rig.reports == [true, false])

        view.removeFromSuperview()
        try await reported([true, false, false], in: rig)
        #expect(rig.reports == [true, false, false])
        rig.onScreen = true
        rig.occlusionChanged(in: rig.window)
        try await settle()
        #expect(rig.reports == [true, false, false])
    }

    @Test("A window that was never shown is not on screen")
    func neverShown() {
        #expect(!WindowVisibilityView.isOnScreen(Rig().window))
    }
}
