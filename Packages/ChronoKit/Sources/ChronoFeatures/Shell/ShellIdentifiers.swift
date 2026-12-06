import ChronoCore

/// Accessibility identifiers of the shell, declared once (spec foundation, NFR MN4). The UI tests use the same
/// strings; `ShellAccessibilityIDTests` pins them so the two can't drift apart.
public enum ShellAccessibilityID {
    public static func screen(_ route: ShellRoute) -> String { "screen.\(route.rawValue)" }
    public static func sidebarRow(_ route: ShellRoute) -> String { "sidebar.\(route.rawValue)" }
    public static let sidebar = "sidebar"
    public static let sidebarHeader = "sidebar.header"
    public static let projectsList = "sidebar.projectsList"
    public static let sidebarFooter = "sidebar.footer"
    public static let newTag = "sidebar.newTag"
    public static let date = "toolbar.date"
    public static let search = "toolbar.search"
    public static let quickStartHint = "toolbar.quickStartHint"
    public static let startupError = "startup.error"
    /// The theme card of the Appearance screen.
    public static func themeCard(_ theme: AppearanceTheme) -> String { "appearance.theme.\(theme.rawValue)" }
}

/// SF Symbol names the shell draws (NFR MN4).
public enum ShellSymbol {
    /// The route's symbol in the sidebar and on its placeholder screen.
    public static func route(_ route: ShellRoute) -> String {
        switch route {
        case .tracker: "timer"
        case .timeline: "calendar.day.timeline.left"
        case .analytics: "chart.line.uptrend.xyaxis"
        case .tags: "tag"
        case .schedule: "slider.horizontal.3"
        case .appearance: "paintpalette"
        case .portability: "externaldrive"
        }
    }

    public static let newTag = "plus"
    public static let date = "calendar"
    public static let breadcrumb = "chevron.right"
    public static let themeSelected = "checkmark.circle.fill"
    public static let startupWarning = "exclamationmark.triangle.fill"
}

/// `UserDefaults` keys and suites: window and UI state only (persistence boundary).
public enum DefaultsKey {
    /// The last route's raw value. UI tests override it with `-shell.lastRoute tracker`.
    public static let lastRoute = "shell.lastRoute"
    /// The suite previews use, so they never change the app's remembered state.
    public static let previewSuite = "local.chrono.preview"
}

extension SettingKey {
    /// The chosen `ThemeID`, stored as JSON (spec "Theme and Remembered State").
    public static let appearanceTheme = SettingKey("appearance.theme")
}
