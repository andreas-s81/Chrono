import AppKit
import SwiftUI

/// ⌥− and ⌥+ move the selected day's target (spec timeline D16). A key equivalent would take "–" and "±" away from
/// every text field, so this watches the window's key events and leaves them alone while a field or a sheet has
/// them, as `SpaceKeyMonitor` does for Space.
struct TargetKeyMonitor: NSViewRepresentable {
    /// −1 or +1.
    let action: (Int) -> Void

    func makeNSView(context: Context) -> TargetKeyView {
        TargetKeyView(action: action)
    }

    func updateNSView(_ view: TargetKeyView, context: Context) {
        view.action = action
    }
}

final class TargetKeyView: NSView {
    var action: (Int) -> Void
    private var monitor: Any?

    init(action: @escaping (Int) -> Void) {
        self.action = action
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return handle(event)
        }
    }

    /// `nil` swallows the event after acting on it. `charactersIgnoringModifiers` keeps Shift's effect, so ⌥⇧= (the
    /// way to type ⌥+) arrives as "+".
    func handle(_ event: NSEvent) -> NSEvent? {
        guard let window, event.window === window, window.attachedSheet == nil,
            event.modifierFlags.contains(.option), event.modifierFlags.isDisjoint(with: [.command, .control]),
            !(window.firstResponder is NSText)
        else { return event }
        switch event.charactersIgnoringModifiers {
        case "-": action(-1)
        case "=", "+": action(1)
        default: return event
        }
        return nil
    }
}
