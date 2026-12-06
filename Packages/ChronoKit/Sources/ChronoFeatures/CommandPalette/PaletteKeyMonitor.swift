import AppKit
import SwiftUI

/// ↑, ↓ and Esc for the palette (spec command-palette D9). A text field's editor may take the arrow keys before
/// `onKeyPress` sees them, and a sheet has no Esc without a cancel button, so this watches the sheet's key events
/// instead, as `SpaceKeyMonitor` does for Space. It also hands the search field the focus when the sheet appears.
struct PaletteKeyMonitor: NSViewRepresentable {
    let up: () -> Void
    let down: () -> Void
    let escape: () -> Void

    func makeNSView(context: Context) -> PaletteKeyView {
        PaletteKeyView(keys: self)
    }

    func updateNSView(_ view: PaletteKeyView, context: Context) {
        view.keys = self
    }
}

/// Invisible; it lives as long as the sheet does and watches only its own window.
final class PaletteKeyView: NSView {
    private enum KeyCode {
        static let escape: UInt16 = 53
        static let down: UInt16 = 125
        static let up: UInt16 = 126
    }

    var keys: PaletteKeyMonitor
    private var monitor: Any?

    init(keys: PaletteKeyMonitor) {
        self.keys = keys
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
            self?.handle(event) ?? event
        }
        // The sheet's first text field should hold the focus at once, so typing needs no click.
        Task { [weak self] in
            guard let window = self?.window, !(window.firstResponder is NSText) else { return }
            window.makeFirstResponder(window.contentView?.firstTextField)
        }
    }

    /// `nil` swallows the event after acting on it.
    func handle(_ event: NSEvent) -> NSEvent? {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .subtracting([.numericPad, .function])
        guard let window, event.window === window, modifiers.isEmpty else { return event }
        switch event.keyCode {
        case KeyCode.up: keys.up()
        case KeyCode.down: keys.down()
        case KeyCode.escape: keys.escape()
        default: return event
        }
        return nil
    }
}

extension NSView {
    fileprivate var firstTextField: NSTextField? {
        if let field = self as? NSTextField, field.acceptsFirstResponder { return field }
        return subviews.lazy.compactMap(\.firstTextField).first
    }
}
