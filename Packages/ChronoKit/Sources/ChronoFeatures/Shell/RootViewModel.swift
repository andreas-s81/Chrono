import ChronoDesign
import Observation

/// State for the main window's root. Grows into navigation state in `app-shell`.
@MainActor
@Observable
public final class RootViewModel {
    public let title = "Chrono"
    /// The active theme. `app-shell` loads and saves the choice; changing it recolours the window at once.
    public var theme: ChronoTheme = .obsidian

    public init() {}
}
