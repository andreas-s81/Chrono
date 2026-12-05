import AppKit
import ChronoFeatures
import SwiftUI
import Testing

/// Draws views off-screen for the rendering tests, and writes PNGs for review when `CHRONO_GALLERY_DIR` is set
/// (`make gallery`).
@MainActor
enum Offscreen {
    /// Puts `view` in an off-screen window, so the toolbar is drawn too, and writes the window's content as a PNG
    /// for review (`make gallery`).
    static func writePNG(_ view: some View, to url: URL, size: CGSize? = nil) throws {
        let window = window(view, size: size)
        let content = try #require(window.contentView?.superview ?? window.contentView)
        let bitmap = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: bitmap)
        try #require(bitmap.representation(using: .png, properties: [:])).write(to: url)
    }

    /// Hosts `view`, lays it out at its fitting size, draws it into a bitmap and returns the size.
    static func draw(_ view: some View) -> CGSize {
        AppAppearance.registerFonts()
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        if let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: bitmap)
        }
        return size
    }

    /// Puts `view` in an off-screen window titled "Chrono", as the app's `Window` scene does, so toolbar content
    /// is built, then lays it out and draws it. The window is never shown.
    static func window(_ view: some View, size: CGSize? = nil) -> NSWindow {
        AppAppearance.registerFonts()
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Chrono"
        window.isReleasedWhenClosed = false
        // Views without an ideal size, such as a ScrollView, would otherwise shrink the window to nothing.
        if let size { window.setContentSize(size) }
        window.layoutIfNeeded()
        if let content = window.contentView, let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
            content.cacheDisplay(in: content.bounds, to: bitmap)
        }
        return window
    }

    /// Writes `view` to `<CHRONO_GALLERY_DIR>/<name>.png` when the variable is set; does nothing otherwise.
    static func writeGalleryPNG(_ view: some View, named name: String, size: CGSize? = nil) throws {
        guard let directory = ProcessInfo.processInfo.environment["CHRONO_GALLERY_DIR"] else { return }
        try writePNG(view, to: URL(filePath: directory).appending(path: "\(name).png"), size: size)
    }
}
