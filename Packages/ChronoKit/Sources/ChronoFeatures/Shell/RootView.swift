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
        let colors = model.theme.design.colors
        NavigationSplitView {
            SidebarView(
                selectedRoute: model.selectedRoute, content: content, canAddTag: model.isEnabled(.newTag),
                select: { model.select($0) }, addTag: { model.perform(.newTag) }
            )
            .navigationSplitViewColumnWidth(
                min: SidebarLayout.minWidth, ideal: SidebarLayout.idealWidth, max: SidebarLayout.maxWidth)
        } detail: {
            RouteScreen(route: model.selectedRoute, screen: screen(for: model.selectedRoute))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(colors.surfaceBase)
        }
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
        .toolbar { ShellToolbar(model: model, quickStartHint: content.quickStartHint) }
        // The sidebar header shows "Chrono" in the design's font. The window keeps its title for the Window menu,
        // accessibility and the UI tests.
        .toolbar(removing: .title)
        .toolbarBackground(colors.surfaceBase, for: .windowToolbar)
        .toolbarBackground(.visible, for: .windowToolbar)
        .sheet(isPresented: sheetIsPresented, onDismiss: { content.sheet?.onDismiss() }) {
            content.sheet?.content()
        }
        .alert(ShellStrings.themeSaveFailedTitle, isPresented: saveErrorIsPresented) {
            Button(ShellStrings.ok, role: .cancel) {}
        } message: {
            Text(ShellStrings.themeSaveFailedMessage(model.saveError ?? ""))
        }
        .chronoTheme(model.theme.design)
        .task { await model.load() }
    }

    /// The module's screen, except Appearance, which the shell owns because it is the shell's own state.
    private func screen(for route: ShellRoute) -> (() -> AnyView)? {
        guard route == .appearance else { return content.screens[route] }
        return { AnyView(AppearanceScreen(model: model)) }
    }

    /// The window can't be made smaller than this (spec "Window Behaviour").
    public static let minimumSize = WindowLayout.minimumSize

    private var sheetIsPresented: Binding<Bool> {
        Binding(
            get: { content.sheet?.isPresented() ?? false },
            set: { content.sheet?.setPresented($0) })
    }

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
            EmptyState(symbol: route.symbol, title: route.screenTitle, message: ShellStrings.notBuiltYet)
                .accessibilityIdentifier(route.screenIdentifier)
        }
    }
}

#Preview {
    // A suite of its own, so the preview doesn't change the app's remembered route.
    RootView(
        model: RootViewModel(
            settings: InMemoryStores().settings,
            defaults: UserDefaults(suiteName: DefaultsKey.previewSuite) ?? .standard)
    )
    .task { AppAppearance.registerFonts() }
}
