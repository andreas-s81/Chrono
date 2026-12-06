import SwiftUI

/// Every shared component in the gallery and the states it is shown in (spec criterion 4). A `CaseIterable` enum
/// rather than a list of type-erased views, so nothing is left out and no `AnyView` is needed (NFR AR8).
enum GalleryComponent: String, CaseIterable, Identifiable {
    case chronoCard = "ChronoCard"
    case statTile = "StatTile"
    case sectionHeader = "SectionHeader"
    case emptyState = "EmptyState"
    case progressBar = "ChronoProgressBar"
    case segmentedDashes = "SegmentedDashes"
    case tagPill = "TagPill"
    case colorDot = "ColorDot"
    case keycap = "Keycap"
    case statusBadge = "StatusBadge"
    case buttonStyle = "ChronoButtonStyle"
    case segmentedControl = "ChronoSegmentedControl"
    case textField = "ChronoTextField"
    case progressRing = "ProgressRing"
    case searchField = "ChronoSearchField"
    case shortcutHint = "ShortcutHint"
    case iconButtonStyle = "ChronoIconButtonStyle"
    case appIcon = "ChronoAppIcon"
    case cardHeader = "CardHeader"
    case cardDivider = "CardDivider"
    case settingRow = "SettingRow"
    case choiceTile = "ChoiceTile"

    var id: Self { self }
    var name: String { rawValue }

    /// The states shown, in order.
    var states: [String] {
        switch self {
        case .chronoCard: ["standard", "hero"]
        case .statTile: ["plain", "with dashes", "with progress"]
        case .sectionHeader: ["count and trailing", "one entry", "title only"]
        case .emptyState: ["default"]
        case .progressBar: ["0%", "68%", "100%"]
        case .segmentedDashes: ["0 of 5", "4 of 5", "5 of 5"]
        case .tagPill: ["regular", "compact", "invalid colour"]
        case .colorDot: ["tag palette", "invalid colour", "12 pt"]
        case .keycap: ["⌘1", "⌥Space", "⌘⏎", "Space"]
        case .statusBadge: ["recording", "paused", "idle"]
        case .buttonStyle: ["primary", "glowing", "secondary", "destructive", "disabled", "pill", "rounded"]
        case .segmentedControl: ["first selected", "middle selected"]
        case .textField: ["filled", "empty with prompt"]
        case .progressRing: ["0%", "90%", "100%", "over 100%", "compact"]
        case .searchField: ["launcher with shortcut", "field with prompt"]
        case .shortcutHint: ["Space", "⌘⏎", "⌥Space"]
        case .iconButtonStyle: ["normal", "compact", "disabled"]
        case .appIcon: ["20 pt", "64 pt"]
        case .cardHeader: ["plain", "with control"]
        case .cardDivider: ["default"]
        case .settingRow: ["with toggle"]
        case .choiceTile: ["selected", "unselected"]
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        case .chronoCard: GalleryDemos.cards
        case .statTile: GalleryDemos.statTiles
        case .sectionHeader: GalleryDemos.sectionHeaders
        case .emptyState: GalleryDemos.emptyState
        case .progressBar: GalleryDemos.progressBars
        case .segmentedDashes: GalleryDemos.dashes
        case .tagPill: GalleryDemos.tagPills
        case .colorDot: GalleryDemos.colorDots
        case .keycap: GalleryDemos.keycaps
        case .statusBadge: GalleryDemos.statusBadges
        case .buttonStyle: GalleryDemos.buttons
        case .segmentedControl: GalleryDemos.segmentedControls
        case .textField: GalleryDemos.textFields
        case .progressRing: GalleryDemos.rings
        case .searchField: GalleryDemos.searchFields
        case .shortcutHint: GalleryDemos.shortcutHints
        case .iconButtonStyle: GalleryDemos.iconButtons
        case .appIcon: GalleryDemos.appIcons
        case .cardHeader: GalleryDemos.cardHeaders
        case .cardDivider: GalleryDemos.cardDividers
        case .settingRow: GalleryDemos.settingRows
        case .choiceTile: GalleryDemos.choiceTiles
        }
    }
}

/// Sample SF Symbols for the gallery and previews (NFR MN4).
enum GallerySymbol {
    static let add = "plus"
    static let edit = "pencil"
    static let discard = "trash"
    static let schedule = "calendar"
}

/// Sizes used only by the gallery (NFR MN1).
enum GalleryLayout {
    static let width: CGFloat = 1280
    static let swatch = CGSize(width: 48, height: 36)
    static let swatchColumnWidth: CGFloat = 270
    static let labelColumnWidth: CGFloat = 260
    static let barWidth: CGFloat = 420
    static let fieldWidth: CGFloat = 520
    static let searchWidth: CGFloat = 320
    static let tokenColumns = 4
    static let largeIcon: CGFloat = 64
    static let largeDot: CGFloat = 12
}

/// The sample views for each gallery component, with the design's sample data.
@MainActor
enum GalleryDemos {
    static var cards: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            ChronoCard { Text("Standard card, radius 12").chronoFont(.body) }
            ChronoCard(style: .hero) { Text("Hero card, radius 16").chronoFont(.sectionHeader) }
        }
    }

    static var statTiles: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            StatTile(title: "Logged Today", value: "05:24", trailing: "/ 8h 00m")
            StatTile(title: "Focus Sessions", value: "4", trailing: "completed") {
                SegmentedDashes(filled: 4, total: 5, label: "Focus sessions")
            }
            StatTile(title: "Daily Target (68%)", value: "68%", trailing: "2h 36m left") {
                ChronoProgressBar(fraction: 0.68, label: "Daily target")
            }
        }
    }

    static var sectionHeaders: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SectionHeader(title: "Today's Timeline Log", count: 5, trailing: "Afternoon Block: 3h 04m")
            SectionHeader(title: "Tags", count: 1)
            SectionHeader(title: "Weekly Summary")
        }
    }

    static var emptyState: some View {
        ChronoCard {
            EmptyState(symbol: "tray", title: "No entries yet", message: "Start a timer to log time.")
        }
    }

    static var progressBars: some View {
        VStack(spacing: Spacing.md) {
            ChronoProgressBar(fraction: 0)
            ChronoProgressBar(fraction: 0.68)
            ChronoProgressBar(fraction: 1)
        }
        .frame(width: GalleryLayout.barWidth)
    }

    static var dashes: some View {
        HStack(spacing: Spacing.xxl) {
            SegmentedDashes(filled: 0, total: 5)
            SegmentedDashes(filled: 4, total: 5)
            SegmentedDashes(filled: 5, total: 5)
        }
    }

    static var tagPills: some View {
        HStack(spacing: Spacing.md) {
            TagPill(name: "deepwork", colorHex: "#ff6b35")
            TagPill(name: "interface", colorHex: "#4ea8de")
            TagPill(name: "engineering", colorHex: "#f9a03f", size: .compact)
            TagPill(name: "fallback", colorHex: "not a colour", size: .compact)
        }
    }

    static var colorDots: some View {
        HStack(spacing: Spacing.md) {
            ForEach(TagPalette.presets, id: \.self) { ColorDot(colorHex: $0) }
            ColorDot(colorHex: nil)
            ColorDot(colorHex: "#2ec4b6", diameter: GalleryLayout.largeDot)
        }
    }

    static var keycaps: some View {
        HStack(spacing: Spacing.md) {
            Keycap("⌘1")
            Keycap("⌥Space")
            Keycap("⌘⏎")
            Keycap("Space")
        }
    }

    static var statusBadges: some View {
        HStack(spacing: Spacing.md) {
            StatusBadge(state: .recording)
            StatusBadge(state: .paused)
            StatusBadge(state: .idle)
        }
    }

    static var buttons: some View {
        HStack(spacing: Spacing.lg) {
            Button("Start") {}.buttonStyle(.chrono(.primary))
            Button("Pause (Space)") {}.buttonStyle(.chrono(.primary, glowing: true))
            Button("Log Entry") {}.buttonStyle(.chrono(.secondary))
            Button("Delete") {}.buttonStyle(.chrono(.destructive))
            Button("Disabled") {}.buttonStyle(.chrono(.primary)).disabled(true)
            Button("Rounded") {}.buttonStyle(.chrono(.secondary, shape: .rounded))
        }
        .padding(.vertical, Spacing.lg)
    }

    static var segmentedControls: some View {
        HStack(spacing: Spacing.xl) {
            ChronoSegmentedControl("Grid size", selection: .constant(15), options: [15, 30, 60]) { "\($0)m" }
            ChronoSegmentedControl("Range", selection: .constant("30D"), options: ["7D", "30D", "90D", "YTD"])
        }
    }

    static var textFields: some View {
        VStack(spacing: Spacing.md) {
            ChronoTextField("Current focus item", text: .constant("Refactoring telemetry ingestion pipeline"))
            ChronoTextField("New tag", text: .constant(""), prompt: "What are you working on?")
        }
        .frame(width: GalleryLayout.fieldWidth)
    }

    static var rings: some View {
        HStack(spacing: Spacing.xl) {
            ProgressRing(fraction: 0, centerLabel: "6h")
            ProgressRing(fraction: 0.9, centerLabel: "6h")
            ProgressRing(fraction: 1, centerLabel: "8h")
            ProgressRing(fraction: 1.25, centerLabel: "8h")
            ProgressRing(fraction: 0.68, diameter: .compact)
        }
    }

    static var searchFields: some View {
        HStack(spacing: Spacing.xl) {
            ChronoSearchField.button("Quick search or command…", shortcut: "⌘K") {}
            ChronoSearchField("Filter tags", text: .constant(""), prompt: "Filter tags…")
        }
        .frame(width: GalleryLayout.searchWidth * 2)
    }

    static var shortcutHints: some View {
        HStack(spacing: Spacing.xl) {
            ShortcutHint(keys: "Space", label: "Toggle timer")
            ShortcutHint(keys: "⌘⏎", label: "Log session")
            ShortcutHint(keys: "⌥Space", label: "quick start")
        }
    }

    static var iconButtons: some View {
        HStack(spacing: Spacing.md) {
            Button("New Tag", systemImage: GallerySymbol.add) {}.buttonStyle(.chronoIcon())
            Button("Edit", systemImage: GallerySymbol.edit) {}.buttonStyle(.chronoIcon(size: .compact))
            Button("Discard", systemImage: GallerySymbol.discard) {}.buttonStyle(.chronoIcon()).disabled(true)
        }
    }

    static var appIcons: some View {
        HStack(spacing: Spacing.lg) {
            ChronoAppIcon()
            ChronoAppIcon(size: GalleryLayout.largeIcon)
        }
    }
}
