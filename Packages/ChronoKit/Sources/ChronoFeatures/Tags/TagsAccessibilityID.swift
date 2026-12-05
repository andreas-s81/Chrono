import Foundation

/// Accessibility identifiers of the tags module (NFR MN4), for UI tests.
public enum TagsAccessibilityID {
    /// A tag's row in the sidebar.
    public static func sidebarTag(_ name: String) -> String { "sidebar.tag.\(name)" }
    /// A tag's card on the Projects & Tags screen.
    public static func card(_ name: String) -> String { "tags.card.\(name)" }
    /// The header's Create Tag pill.
    public static let create = "tags.create"
    /// The ghost "New Project Bucket" card.
    public static let ghostCard = "tags.card.new"
    /// The sheet's Save Tag button.
    public static let sheetSave = "tags.sheet.save"
    /// The sheet's fields.
    public static let sheetName = "tags.sheet.name"
    public static let sheetCode = "tags.sheet.code"
    public static let sheetTarget = "tags.sheet.target"
    /// The filter field, the "Show Archived" switch, the grid/table switch and Clear Filter.
    public static let filter = "tags.filter"
    public static let showArchived = "tags.showArchived"
    public static let viewMode = "tags.viewMode"
    public static let clearFilter = "tags.clearFilter"
    /// The table view.
    public static let table = "tags.table"
    /// A card's `⋯` menu and Start button.
    public static func menu(_ name: String) -> String { "tags.menu.\(name)" }
    public static func start(_ name: String) -> String { "tags.start.\(name)" }
    /// The sheet's colour swatches, by preset position.
    public static func swatch(_ index: Int) -> String { "tags.sheet.swatch.\(index)" }
}
