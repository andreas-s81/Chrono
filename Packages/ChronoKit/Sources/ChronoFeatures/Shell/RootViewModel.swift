import Observation

/// State for the main window's root. Grows into navigation state in `app-shell`.
@MainActor
@Observable
public final class RootViewModel {
    public let title = "Chrono"

    public init() {}
}
