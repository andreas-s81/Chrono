import AppKit
import SwiftUI

extension View {
    /// Keeps `isOnScreen` true only while the window holding this view can be seen: not closed, minimised, hidden or
    /// fully covered. Looping animations follow it, because they keep drawing in a window nobody sees (NFR QA2).
    func followsWindowVisibility(_ isOnScreen: Binding<Bool>) -> some View {
        background(WindowVisibilityReader(isOnScreen: isOnScreen).accessibilityHidden(true))
    }
}

private struct WindowVisibilityReader: NSViewRepresentable {
    @Binding var isOnScreen: Bool

    func makeNSView(context: Context) -> WindowVisibilityView {
        WindowVisibilityView { isOnScreen = $0 }
    }

    func updateNSView(_ view: WindowVisibilityView, context: Context) {}
}

/// Invisible; reports its window's occlusion state.
final class WindowVisibilityView: NSView {
    private let isOnScreen: @MainActor (NSWindow) -> Bool
    private let onChange: (Bool) -> Void

    static func isOnScreen(_ window: NSWindow) -> Bool {
        window.occlusionState.contains(.visible)
    }

    init(
        isOnScreen: @escaping @MainActor (NSWindow) -> Bool = { WindowVisibilityView.isOnScreen($0) },
        onChange: @escaping (Bool) -> Void
    ) {
        self.isOnScreen = isOnScreen
        self.onChange = onChange
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        if let window {
            center.addObserver(
                self, selector: #selector(report), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        report()
    }

    @objc private func report() {
        // On the next turn: this is called during view updates, where SwiftUI state must not change.
        Task { [weak self] in
            guard let self else { return }
            onChange(window.map(isOnScreen) ?? false)
        }
    }
}
