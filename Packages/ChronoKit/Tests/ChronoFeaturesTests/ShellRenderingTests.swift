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
    @Test("The root view lays out and draws on every route in every theme", arguments: AppearanceTheme.allCases)
    func rootViewDraws(theme: AppearanceTheme) async throws {
        let scratch = try ScratchDefaults()
        for route in ShellRoute.allCases {
            let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
            await model.choose(theme)
            model.select(route)

            let size = Offscreen.draw(RootView(model: model).frame(width: 900, height: 600))

            #expect(size.width == 900, "\(route.rawValue)")
            #expect(size.height == 600, "\(route.rawValue)")
        }
    }

    @Test("Every slot draws in its place, in every theme", arguments: AppearanceTheme.allCases)
    func filledSlotsDraw(theme: AppearanceTheme) async throws {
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
            let size = Offscreen.draw(view)

            #expect(size == CGSize(width: 1280, height: 820), "\(route.rawValue)")
            if route == .tracker, let directory = ProcessInfo.processInfo.environment["CHRONO_GALLERY_DIR"] {
                try Offscreen.writePNG(
                    view, to: URL(filePath: directory).appending(path: "shell-\(theme.rawValue).png"))
            }
        }
    }

    @Test(
        "In a window, the root view builds its toolbar and draws it in every theme", arguments: AppearanceTheme.allCases
    )
    func rootViewToolbarInWindow(theme: AppearanceTheme) async throws {
        let scratch = try ScratchDefaults()
        let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
        await model.choose(theme)

        var content = ShellContent()
        content.quickStartHint = { AnyView(Text("⌥Space quick start")) }

        let window = Offscreen.window(RootView(model: model, content: content).frame(width: 900, height: 600))

        let toolbar = try #require(window.toolbar)
        #expect(!toolbar.items.isEmpty)
        #expect(window.title == "Chrono")
        #expect(model.title == "Chrono")
    }

    @Test("The startup error view lays out at its fixed width and draws")
    func startupErrorViewDraws() {
        let failure = StartupFailure(path: "/tmp/chrono.sqlite", underlying: "SQLite error 26: file is not a database")

        let size = Offscreen.draw(StartupErrorView(failure: failure))

        #expect(size.width == 520)
        #expect(size.height > 100)
    }
}
