import AppKit

/// Owns the status item and the panel under it (spec menu-bar D1, D14). It decides nothing about the timer: the app
/// says what the item shows and what the panel holds. Needs a real menu bar, so it is checked by hand and by the UI
/// flow, not by unit tests.
@MainActor
public final class StatusItemController: NSObject, NSWindowDelegate {
    private static let gap: CGFloat = 4

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panelTitle: String
    private let makeContent: () -> NSViewController
    private let didClose: () -> Void
    private var panel: ChronoPanel?
    /// The symbol on show: the title changes every second, the symbol only on pause or resume.
    private var symbol: String?

    /// `makeContent` builds the panel's content each time it opens; it is released on closing, so nothing in it
    /// ticks while hidden.
    public init(
        identifier: String, panelTitle: String, makeContent: @escaping () -> NSViewController,
        didClose: @escaping () -> Void
    ) {
        self.panelTitle = panelTitle
        self.makeContent = makeContent
        self.didClose = didClose
        super.init()
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        item.button?.setAccessibilityIdentifier(identifier)
    }

    public var isOpen: Bool { panel != nil }

    /// What the item shows.
    public func show(symbol: String, title: String, accessibility: String) {
        if symbol != self.symbol {
            self.symbol = symbol
            item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        item.button?.title = title
        item.button?.setAccessibilityLabel(accessibility)
    }

    public func toggle() {
        if isOpen { close() } else { open() }
    }

    public func open() {
        guard panel == nil else { return }
        let panel = ChronoPanel()
        panel.contentViewController = makeContent()
        // A borderless window shows no title, but assistive technology reads it.
        panel.title = panelTitle
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.close() }
        self.panel = panel
        panel.layoutIfNeeded()
        place(panel)
        panel.makeKeyAndOrderFront(nil)
    }

    public func close() {
        guard let panel else { return }
        // Cleared first: ordering out resigns key, which would come back here.
        self.panel = nil
        panel.delegate = nil
        panel.orderOut(nil)
        panel.contentViewController = nil
        didClose()
    }

    public func windowDidResignKey(_ notification: Notification) {
        if PanelPlacement.closesOnResign(anchor: anchor, mouse: NSEvent.mouseLocation) { close() }
    }

    public func windowDidResize(_ notification: Notification) {
        // A window grows from its bottom-left corner; keep the top under the item.
        if let panel { place(panel) }
    }

    @objc private func clicked() {
        toggle()
    }

    private var anchor: CGRect? { item.button?.window?.frame }

    private func place(_ panel: NSPanel) {
        guard let anchor, let screen = item.button?.window?.screen ?? NSScreen.main else { return }
        panel.setFrameOrigin(
            PanelPlacement.origin(under: anchor, size: panel.frame.size, within: screen.visibleFrame, gap: Self.gap))
    }
}
