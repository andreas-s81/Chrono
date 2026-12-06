import AppKit
import SwiftUI

/// Space as the timer key (spec tracker D7). A menu key equivalent would take Space away from text fields, and
/// `onKeyPress` only works while focus sits inside the screen, so this watches the window's key events instead and
/// leaves the key alone while a text field, a sheet or another window has it.
struct SpaceKeyMonitor: NSViewRepresentable {
    /// Whether a text field that holds the focus when the view appears gives it up.
    var releasesInitialFocus = true
    let action: () -> Void

    func makeNSView(context: Context) -> SpaceKeyView {
        SpaceKeyView(releasesInitialFocus: releasesInitialFocus, action: action)
    }

    func updateNSView(_ view: SpaceKeyView, context: Context) {
        view.action = action
    }
}

/// Invisible; it lives as long as the screen does and watches only its own window.
final class SpaceKeyView: NSView {
    var action: () -> Void
    private let releasesInitialFocus: Bool
    private var monitor: Any?

    init(releasesInitialFocus: Bool = true, action: @escaping () -> Void) {
        self.releasesInitialFocus = releasesInitialFocus
        self.action = action
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event) ?? event
        }
        guard releasesInitialFocus else { return }
        // macOS may hand a new window's first text field the focus, where Space would only type.
        Task { [weak self] in
            guard let window = self?.window, window.firstResponder is NSText else { return }
            window.makeFirstResponder(nil)
        }
    }

    private func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    /// `nil` swallows the event after acting on it, so a focused button can't toggle a second time.
    func handle(_ event: NSEvent) -> NSEvent? {
        guard let window, event.window === window, window.attachedSheet == nil,
            event.charactersIgnoringModifiers == " ",
            event.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]),
            !(window.firstResponder is NSText)
        else { return event }
        // A held key must not flip the timer back and forth.
        if !event.isARepeat { action() }
        return nil
    }
}
