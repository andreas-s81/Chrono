import Foundation

/// The tags module's user-facing text (NFR MN5), in `ChronoFeatures/Resources/Localizable.xcstrings`. Keys are the
/// English text; plurals use the catalog's plural variants.
enum TagsStrings {
    // Sidebar.
    static func sidebarRowLabel(_ name: String, _ hours: String) -> String {
        String(localized: "\(name), \(hours) this week", bundle: .module)
    }
    static var couldNotLoad: String { String(localized: "Couldn't load tags", bundle: .module) }

    // Screen header.
    static var overline: String { String(localized: "Personal Taxonomy", bundle: .module) }
    static func activeBuckets(_ count: Int) -> String { String(localized: "\(count) Active Buckets", bundle: .module) }
    static var subtitle: String {
        String(localized: "Manage categories and weekly allocation goals.", bundle: .module)
    }
    static func loadFailed(_ reason: String) -> String {
        String(localized: "Chrono couldn't load your tags. \(reason)", bundle: .module)
    }

    // Tiles and cards.
    static var weeklyTargetCap: String { String(localized: "Weekly Target Cap", bundle: .module) }
    /// "37.0 hrs/wk": the number is pre-formatted with one decimal.
    static func hoursPerWeek(_ hours: String) -> String { String(localized: "\(hours) hrs/wk", bundle: .module) }
    static var thisWeek: String { String(localized: "This Week", bundle: .module) }
    static var allTime: String { String(localized: "All-Time", bundle: .module) }
    static func entries(_ count: Int) -> String { String(localized: "\(count) entries", bundle: .module) }
    static func of(_ total: String) -> String { String(localized: "of \(total)", bundle: .module) }
    static var weeklyProgress: String { String(localized: "Weekly Progress", bundle: .module) }
    static var noTarget: String { String(localized: "No target", bundle: .module) }
    static var type: String { String(localized: "Type", bundle: .module) }
    /// "14h 20m / 18h · 79%".
    static func progress(_ logged: String, _ target: String, _ percent: String) -> String {
        String(localized: "\(logged) / \(target) · \(percent)", bundle: .module)
    }

    // Empty state.
    static var emptyTitle: String { String(localized: "No tags yet", bundle: .module) }
    static var emptyMessage: String {
        String(localized: "Create your first tag to group your entries.", bundle: .module)
    }

    // Create / edit sheet.
    static var createTitle: String { String(localized: "Create Lightweight Tag", bundle: .module) }
    static var editTitle: String { String(localized: "Edit Tag", bundle: .module) }
    static var createTag: String { String(localized: "Create Tag", bundle: .module) }
    static var newBucket: String { String(localized: "New Project Bucket", bundle: .module) }
    static var edit: String { String(localized: "Edit…", bundle: .module) }
    static var untitled: String { String(localized: "untitled", bundle: .module) }
    static func targetPerWeek(_ hours: String) -> String {
        String(localized: "Target: \(hours)h / week", bundle: .module)
    }
    static var noWeeklyTarget: String { String(localized: "No weekly target", bundle: .module) }
    static var nameField: String { String(localized: "Tag Name", bundle: .module) }
    static var colorField: String { String(localized: "Color Accent", bundle: .module) }
    static var targetField: String { String(localized: "Target Weekly Hours", bundle: .module) }
    static var targetPrompt: String { String(localized: "None", bundle: .module) }
    static var increaseTarget: String { String(localized: "Increase target", bundle: .module) }
    static var decreaseTarget: String { String(localized: "Decrease target", bundle: .module) }
    static var codeField: String { String(localized: "Short Code", bundle: .module) }
    static var summaryField: String { String(localized: "Description", bundle: .module) }
    static var optional: String { String(localized: "Optional", bundle: .module) }
    static var cancel: String { String(localized: "Cancel", bundle: .module) }
    static var save: String { String(localized: "Save Tag", bundle: .module) }
    static var saveFailedTitle: String { String(localized: "Couldn't save the tag", bundle: .module) }

    // Field messages.
    static var nameInvalid: String {
        String(localized: "Use letters, digits, - and _ only.", bundle: .module)
    }
    static var codeInvalid: String {
        String(localized: "2–4 letters or digits, starting with a letter.", bundle: .module)
    }
    static var targetInvalid: String {
        String(localized: "Between 0.5 and 100 hours, in half hours.", bundle: .module)
    }
    static func tooLong(_ maximum: Int) -> String {
        String(localized: "At most \(maximum) characters.", bundle: .module)
    }
    static func nameTaken(_ name: String) -> String { String(localized: "#\(name) already exists", bundle: .module) }
    static func codeTaken(_ code: String, _ owner: String) -> String {
        String(localized: "\(code) is already used by #\(owner)", bundle: .module)
    }
    static func saveFailed(_ reason: String) -> String {
        String(localized: "Chrono couldn't save the tag. \(reason)", bundle: .module)
    }

    // Filter, view switch and table.
    static var filterLabel: String { String(localized: "Filter tags", bundle: .module) }
    static var filterPrompt: String { String(localized: "Filter tags…", bundle: .module) }
    static var showArchived: String { String(localized: "Show Archived", bundle: .module) }
    static var viewModeLabel: String { String(localized: "View", bundle: .module) }
    static func viewMode(_ mode: TagsViewMode) -> String {
        switch mode {
        case .grid: String(localized: "Grid", bundle: .module)
        case .table: String(localized: "Table", bundle: .module)
        }
    }
    static func noMatch(_ query: String) -> String { String(localized: "No tags match “\(query)”.", bundle: .module) }
    static var clearFilter: String { String(localized: "Clear Filter", bundle: .module) }
    static var weeklyTarget: String { String(localized: "Weekly Target", bundle: .module) }
    static var allTimeLogged: String { String(localized: "All-Time Logged", bundle: .module) }
    /// A table cell with no value.
    static var none: String { String(localized: "—", bundle: .module) }

    // Actions.
    static var start: String { String(localized: "Start", bundle: .module) }
    static var recording: String { String(localized: "Recording", bundle: .module) }
    static func startTag(_ name: String) -> String { String(localized: "Start #\(name)", bundle: .module) }
    static func recordingTag(_ name: String) -> String { String(localized: "Recording #\(name)", bundle: .module) }
    static func tagActions(_ name: String) -> String { String(localized: "Actions for #\(name)", bundle: .module) }
    static var moveUp: String { String(localized: "Move Up", bundle: .module) }
    static var moveDown: String { String(localized: "Move Down", bundle: .module) }
    static var archive: String { String(localized: "Archive", bundle: .module) }
    static var unarchive: String { String(localized: "Unarchive", bundle: .module) }
    static var delete: String { String(localized: "Delete…", bundle: .module) }
    static var deleteTag: String { String(localized: "Delete Tag", bundle: .module) }
    static func deleteTitle(_ name: String) -> String { String(localized: "Delete #\(name)?", bundle: .module) }
    static func deleteMessage(_ count: Int) -> String {
        String(localized: "\(count) entries will lose this tag. The entries stay in your log.", bundle: .module)
    }
    static var actionFailedTitle: String { String(localized: "Couldn't change the tag", bundle: .module) }
    static func actionFailed(_ reason: String) -> String {
        String(localized: "Chrono couldn't change the tag. \(reason)", bundle: .module)
    }

    /// The spoken name of design-system's preset at `index` (`TagPalette.presets`, in its order).
    static func colorName(at index: Int) -> String {
        let names = [
            String(localized: "Orange", bundle: .module), String(localized: "Amber", bundle: .module),
            String(localized: "Blue", bundle: .module), String(localized: "Sky Blue", bundle: .module),
            String(localized: "Periwinkle", bundle: .module), String(localized: "Purple", bundle: .module),
            String(localized: "Teal", bundle: .module), String(localized: "Rose", bundle: .module),
        ]
        return names.indices.contains(index) ? names[index] : String(localized: "Colour", bundle: .module)
    }
    /// The grid's name for VoiceOver.
    static var gridLabel: String { String(localized: "Tag cards", bundle: .module) }
}
