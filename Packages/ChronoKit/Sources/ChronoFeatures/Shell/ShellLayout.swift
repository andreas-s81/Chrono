import CoreGraphics

/// Sizes that belong to the sidebar only (spec "Sidebar", NFR MN1). Shared sizes are tokens in `ChronoDesign`.
public enum SidebarLayout {
    public static let minWidth: CGFloat = 200
    public static let idealWidth: CGFloat = 224
    public static let maxWidth: CGFloat = 280
    public static let appIconSize: CGFloat = 20
}

/// The main window's sizes (spec "Window Behaviour").
public enum WindowLayout {
    public static let defaultSize = CGSize(width: 1280, height: 820)
    public static let minimumSize = CGSize(width: 900, height: 600)
}

/// Toolbar sizes (spec "Toolbar").
enum ToolbarLayout {
    /// The search launcher's width, as in the design.
    static let searchWidth: CGFloat = 300
}

/// The startup error panel's width.
enum StartupErrorLayout {
    static let width: CGFloat = 520
}
