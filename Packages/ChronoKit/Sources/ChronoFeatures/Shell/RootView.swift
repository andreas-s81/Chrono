import ChronoCore
import ChronoDesign
import SwiftUI

/// The main window: the sidebar of routes and the selected route's screen. The app owns `model` and shares it
/// with the menu commands, so the view only observes it.
public struct RootView: View {
    private let model: RootViewModel
    private let content: ShellContent

    /// - Parameter content: what other modules plug in. Empty by default, which shows placeholder screens.
    public init(model: RootViewModel, content: ShellContent = ShellContent()) {
        self.model = model
        self.content = content
    }

    public var body: some View {
        let colors = model.theme.colors
        NavigationSplitView {
            SidebarView(selectedRoute: model.selectedRoute, content: content) { model.select($0) }
                .navigationSplitViewColumnWidth(min: 200, ideal: 224, max: 280)
        } detail: {
            RouteScreen(route: model.selectedRoute, screen: content.screens[model.selectedRoute])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(colors.surfaceBase)
        }
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
        .toolbar { ShellToolbar(model: model) }
        // The toolbar shows its own "Chrono" in the design's font. The window keeps its title for the Window menu,
        // accessibility and the UI tests.
        .toolbar(removing: .title)
        .toolbarBackground(colors.surfaceLow, for: .windowToolbar)
        .toolbarBackground(.visible, for: .windowToolbar)
        .alert("Chrono couldn't save the theme", isPresented: saveErrorIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The theme applies until you quit. \(model.saveError ?? "")")
        }
        .chronoTheme(model.theme)
        .task { await model.load() }
    }

    /// The window can't be made smaller than this (spec "Window Behaviour").
    public static let minimumSize = CGSize(width: 900, height: 600)

    private var saveErrorIsPresented: Binding<Bool> {
        Binding(
            get: { model.saveError != nil },
            set: { isPresented in if !isPresented { model.dismissSaveError() } }
        )
    }
}

/// The selected route's screen: the module's, or a placeholder until it registers one. Both carry the
/// identifier `screen.<route>`, so UI tests don't change when a placeholder is replaced.
struct RouteScreen: View {
    let route: ShellRoute
    let screen: (() -> AnyView)?

    var body: some View {
        if let screen {
            screen()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(route.screenIdentifier)
        } else {
            EmptyState(symbol: route.symbol, title: route.title, message: "Not built yet.")
                .accessibilityIdentifier(route.screenIdentifier)
        }
    }
}

#Preview {
    // A suite of its own, so the preview doesn't change the app's remembered route.
    RootView(
        model: RootViewModel(
            settings: InMemoryStores().settings,
            defaults: UserDefaults(suiteName: "local.chrono.preview") ?? .standard)
    )
    .task { AppAppearance.registerFonts() }
}
