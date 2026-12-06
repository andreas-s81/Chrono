import AppKit

/// The menu-bar panel (spec menu-bar D1, D17): it takes the keyboard without activating Chrono, so the app in front
/// stays in front and the main window stays where it is.
final class ChronoPanel: NSPanel {
    /// Esc, when nothing in the content handled it.
    var onCancel: (() -> Void)?

    init() {
        // `.nonactivatingPanel` has to be in the initialiser: adding it afterwards doesn't reliably take effect.
        super.init(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        // The content draws its own rounded background.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        appearance = NSAppearance(named: .darkAqua)
    }

    /// A borderless window refuses the keyboard unless it says otherwise.
    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}
