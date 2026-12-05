import SwiftUI

/// The main window's root. A placeholder split view until `app-shell` adds navigation.
public struct RootView: View {
    @State private var model: RootViewModel

    public init(model: RootViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationSplitView {
            List {}
                .navigationSplitViewColumnWidth(min: 200, ideal: 240)
                .accessibilityIdentifier("sidebar")
        } detail: {
            ContentUnavailableView(model.title, systemImage: "stopwatch", description: Text("Nothing tracked yet."))
                .accessibilityIdentifier("detail.placeholder")
        }
    }
}

#Preview {
    RootView(model: RootViewModel())
}
