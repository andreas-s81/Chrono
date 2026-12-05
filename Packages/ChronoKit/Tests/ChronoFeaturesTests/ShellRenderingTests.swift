import AppKit
import ChronoFeatures
import SwiftUI
import Testing

/// Draws the shell's views off-screen, the way the design gallery is drawn, to prove they build and lay out
/// with the theme applied.
@MainActor
@Suite("Shell rendering")
struct ShellRenderingTests {
    @Test("The root view lays out and draws")
    func rootViewDraws() {
        let size = Self.draw(RootView(model: RootViewModel()).frame(width: 900, height: 600))

        #expect(size.width == 900)
        #expect(size.height == 600)
    }

    @Test("The startup error view lays out at its fixed width and draws")
    func startupErrorViewDraws() {
        let failure = StartupFailure(path: "/tmp/chrono.sqlite", underlying: "SQLite error 26: file is not a database")

        let size = Self.draw(StartupErrorView(failure: failure))

        #expect(size.width == 520)
        #expect(size.height > 100)
    }

    /// Hosts `view`, lays it out at its fitting size, draws it into a bitmap and returns the size.
    private static func draw(_ view: some View) -> CGSize {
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
}
