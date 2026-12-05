import ChronoDesign
import SwiftUI

/// The main window's root. A placeholder split view until `app-shell` adds navigation.
public struct RootView: View {
    @State private var model: RootViewModel

    public init(model: RootViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        let colors = model.theme.colors
        NavigationSplitView {
            List {}
                .scrollContentBackground(.hidden)
                .background(colors.surfaceLow)
                .navigationSplitViewColumnWidth(min: 200, ideal: 240)
                .accessibilityIdentifier("sidebar")
        } detail: {
            EmptyState(symbol: "stopwatch", title: model.title, message: "Nothing tracked yet.")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(colors.surfaceBase)
                .accessibilityIdentifier("detail.placeholder")
        }
        .chronoTheme(model.theme)
    }
}

#Preview {
    RootView(model: RootViewModel())
        .task { AppAppearance.registerFonts() }
}
