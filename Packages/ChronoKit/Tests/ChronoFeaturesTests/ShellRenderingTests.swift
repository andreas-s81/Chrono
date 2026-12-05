import AppKit
import ChronoCore
import ChronoDesign
import ChronoFeatures
import SwiftUI
import Testing

/// Draws the shell's views off-screen, the way the design gallery is drawn, to prove they build and lay out
/// with the theme applied.
@MainActor
@Suite("Shell rendering")
struct ShellRenderingTests {
    @Test("The root view lays out and draws on every route in both themes", arguments: ThemeID.allCases)
    func rootViewDraws(theme: ThemeID) async throws {
        let scratch = try ScratchDefaults()
        for route in ShellRoute.allCases {
            let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
            await model.choose(theme)
            model.select(route)

            let size = Self.draw(RootView(model: model).frame(width: 900, height: 600))

            #expect(size.width == 900, "\(route.rawValue)")
            #expect(size.height == 600, "\(route.rawValue)")
        }
    }

    @Test("Every slot draws in its place, in both themes", arguments: ThemeID.allCases)
    func filledSlotsDraw(theme: ThemeID) async throws {
        let scratch = try ScratchDefaults()
        var content = ShellContent()
        content.screens[.tracker] = { AnyView(Text("Stub tracker screen")) }
        content.projectsList = { AnyView(Text("#deepwork")) }
        content.sidebarFooter = { AnyView(Text("Today's Target")) }
        content.leadingIndicators[.tracker] = { AnyView(Circle().frame(width: 8, height: 8)) }
        content.quickStartHint = { AnyView(Text("⌥Space quick start")) }
        for route in [ShellRoute.tracker, .tags] {
            let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
            await model.choose(theme)
            model.select(route)

            let view = RootView(model: model, content: content).frame(width: 1280, height: 820)
            let size = Self.draw(view)

            #expect(size == CGSize(width: 1280, height: 820), "\(route.rawValue)")
            if route == .tracker, let directory = ProcessInfo.processInfo.environment["CHRONO_GALLERY_DIR"] {
                try Self.writePNG(view, to: URL(filePath: directory).appending(path: "shell-\(theme.rawValue).png"))
            }
        }
    }

    @Test("In a window, the root view builds its toolbar and draws it in both themes", arguments: ThemeID.allCases)
    func rootViewToolbarInWindow(theme: ThemeID) async throws {
        let scratch = try ScratchDefaults()
        let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
        await model.choose(theme)

        var content = ShellContent()
        content.quickStartHint = { AnyView(Text("⌥Space quick start")) }

        let window = Self.window(RootView(model: model, content: content).frame(width: 900, height: 600))

        let toolbar = try #require(window.toolbar)
        #expect(!toolbar.items.isEmpty)
        #expect(window.title == "Chrono")
        #expect(model.title == "Chrono")
    }

    @Test("The startup error view lays out at its fixed width and draws")
    func startupErrorViewDraws() {
        let failure = StartupFailure(path: "/tmp/chrono.sqlite", underlying: "SQLite error 26: file is not a database")

        let size = Self.draw(StartupErrorView(failure: failure))

        #expect(size.width == 520)
        #expect(size.height > 100)
    }

    /// Puts `view` in an off-screen window, so the toolbar is drawn too, and writes the window's content as a PNG
    /// for review (`make gallery`).
    private static func writePNG(_ view: some View, to url: URL) throws {
        let window = Self.window(view)
        let content = try #require(window.contentView?.superview ?? window.contentView)
        let bitmap = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: bitmap)
        try #require(bitmap.representation(using: .png, properties: [:])).write(to: url)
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

    /// Puts `view` in an off-screen window titled "Chrono", as the app's `Window` scene does, so toolbar content
    /// is built, then lays it out and draws it. The window is never shown.
    private static func window(_ view: some View) -> NSWindow {
        AppAppearance.registerFonts()
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Chrono"
        window.isReleasedWhenClosed = false
        window.layoutIfNeeded()
        if let content = window.contentView, let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
            content.cacheDisplay(in: content.bounds, to: bitmap)
        }
        return window
    }
}
