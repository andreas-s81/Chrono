import AppKit
import ChronoCore
import SwiftUI
import Testing

@testable import ChronoFeatures

/// The menu items `ShellCommands` is built from, drawn off-screen with a model and without one (failed startup).
@MainActor
@Suite("Shell menu items")
struct ShellMenuItemTests {
    @Test("Every route, action and theme item draws, with and without a model")
    func itemsDraw() throws {
        let scratch = try ScratchDefaults()
        let model = RootViewModel(settings: InMemoryStores().settings, defaults: scratch.defaults)
        for candidate in [model, nil] {
            let menu = VStack {
                ForEach(ShellRoute.allCases) { route in
                    RouteMenuItem(model: candidate, route: route, title: route.screenTitle)
                }
                ForEach(ShellAction.allCases, id: \.self) { action in
                    ActionMenuItem(model: candidate, action: action)
                }
                ThemeMenuPicker(model: candidate)
            }

            let host = NSHostingView(rootView: menu)
            host.frame = CGRect(origin: .zero, size: host.fittingSize)
            host.layoutSubtreeIfNeeded()

            #expect(host.fittingSize.height > 0)
        }
        #expect(ShellCommands.mainWindowID == "main")
    }
}
