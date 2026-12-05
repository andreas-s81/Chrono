import SwiftUI

/// Every token, text style and component in one theme, for review against `screen.png`.
/// `make gallery` renders it for both themes to `build/gallery/`.
public struct DesignGalleryView: View {
    /// One component and the states it is shown in. The view draws exactly this list.
    struct Component {
        let name: String
        let states: [String]
        let content: @MainActor () -> AnyView
    }

    private let theme: ChronoTheme

    public init(theme: ChronoTheme) {
        self.theme = theme
    }

    static func tokens(for theme: ChronoTheme) -> [ColorValues.Token] {
        theme.colors.rgba.tokens
    }

    static let styles = ChronoTextStyle.allStyles

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.huge) {
            header
            section("Colour tokens") { tokenGrid }
            section("Typography") { typography }
            section("Components") { components }
        }
        .padding(Spacing.huge)
        .frame(width: 1280, alignment: .leading)
        .background(theme.colors.surfaceBase)
        .chronoTheme(theme)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Chrono design gallery").chronoFont(.label).foregroundStyle(theme.colors.textMuted)
            Text(Self.themeName(theme.id)).chronoFont(.metric).foregroundStyle(theme.colors.textPrimary)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            SectionHeader(title: title)
            content()
        }
    }

    private var tokenGrid: some View {
        let tokens = Self.tokens(for: theme)
        let columns = 4
        return Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.lg) {
            ForEach(Array(stride(from: 0, to: tokens.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(tokens[start..<min(start + columns, tokens.count)], id: \.name) { swatch($0) }
                }
            }
        }
    }

    private func swatch(_ token: ColorValues.Token) -> some View {
        HStack(spacing: Spacing.lg) {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .fill(Color(token.rgba))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                        .strokeBorder(theme.colors.borderSubtle, lineWidth: 1)
                )
                .frame(width: 48, height: 36)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(token.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                Text(token.rgba.hexString).chronoFont(.monoCaption).foregroundStyle(theme.colors.textSecondary)
            }
        }
        .frame(width: 270, alignment: .leading)
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ForEach(Self.styles, id: \.name) { style in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(style.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                        Text(Self.describe(style)).chronoFont(.monoCaption).foregroundStyle(theme.colors.textMuted)
                    }
                    .frame(width: 260, alignment: .leading)
                    Text(Self.sample(for: style))
                        .chronoFont(style)
                        .foregroundStyle(theme.colors.textPrimary)
                }
            }
        }
    }

    private var components: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            ForEach(Self.components, id: \.name) { component in
                HStack(alignment: .top, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(component.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                        Text(component.states.joined(separator: " · "))
                            .chronoFont(.caption)
                            .foregroundStyle(theme.colors.textMuted)
                    }
                    .frame(width: 260, alignment: .leading)
                    component.content()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: Content model

    static var components: [Component] {
        [
            Component(name: "ChronoCard", states: ["standard", "hero"]) {
                AnyView(
                    HStack(alignment: .top, spacing: Spacing.xl) {
                        ChronoCard { Text("Standard card, radius 12").chronoFont(.body) }
                        ChronoCard(style: .hero) { Text("Hero card, radius 16").chronoFont(.sectionHeader) }
                    })
            },
            Component(name: "StatTile", states: ["plain", "with dashes", "with progress"]) {
                AnyView(
                    HStack(alignment: .top, spacing: Spacing.xl) {
                        StatTile(title: "Logged Today", value: "05:24", trailing: "/ 8h 00m")
                        StatTile(title: "Focus Sessions", value: "4", trailing: "completed") {
                            SegmentedDashes(filled: 4, total: 5, label: "Focus sessions")
                        }
                        StatTile(title: "Daily Target (68%)", value: "68%", trailing: "2h 36m left") {
                            ChronoProgressBar(fraction: 0.68, label: "Daily target")
                        }
                    })
            },
            Component(name: "SectionHeader", states: ["count and trailing", "one entry", "title only"]) {
                AnyView(
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        SectionHeader(title: "Today's Timeline Log", count: 5, trailing: "Afternoon Block: 3h 04m")
                        SectionHeader(title: "Tags", count: 1)
                        SectionHeader(title: "Weekly Summary")
                    })
            },
            Component(name: "EmptyState", states: ["default"]) {
                AnyView(
                    ChronoCard {
                        EmptyState(symbol: "tray", title: "No entries yet", message: "Start a timer to log time.")
                    })
            },
            Component(name: "ChronoProgressBar", states: ["0%", "68%", "100%"]) {
                AnyView(
                    VStack(spacing: Spacing.md) {
                        ChronoProgressBar(fraction: 0)
                        ChronoProgressBar(fraction: 0.68)
                        ChronoProgressBar(fraction: 1)
                    }
                    .frame(width: 420))
            },
            Component(name: "SegmentedDashes", states: ["0 of 5", "4 of 5", "5 of 5"]) {
                AnyView(
                    HStack(spacing: Spacing.xxl) {
                        SegmentedDashes(filled: 0, total: 5)
                        SegmentedDashes(filled: 4, total: 5)
                        SegmentedDashes(filled: 5, total: 5)
                    })
            },
            Component(name: "TagPill", states: ["regular", "compact", "invalid colour"]) {
                AnyView(
                    HStack(spacing: Spacing.md) {
                        TagPill(name: "deepwork", colorHex: "#ff6b35")
                        TagPill(name: "interface", colorHex: "#4ea8de")
                        TagPill(name: "engineering", colorHex: "#f9a03f", size: .compact)
                        TagPill(name: "fallback", colorHex: "not a colour", size: .compact)
                    })
            },
            Component(name: "ColorDot", states: ["tag palette", "invalid colour", "12 pt"]) {
                AnyView(
                    HStack(spacing: Spacing.md) {
                        ForEach(TagPalette.presets, id: \.self) { ColorDot(colorHex: $0) }
                        ColorDot(colorHex: nil)
                        ColorDot(colorHex: "#2ec4b6", diameter: 12)
                    })
            },
            Component(name: "Keycap", states: ["⌘1", "⌥Space", "⌘⏎", "Space"]) {
                AnyView(
                    HStack(spacing: Spacing.md) {
                        Keycap("⌘1")
                        Keycap("⌥Space")
                        Keycap("⌘⏎")
                        Keycap("Space")
                    })
            },
            Component(name: "StatusBadge", states: ["recording", "paused", "idle"]) {
                AnyView(
                    HStack(spacing: Spacing.md) {
                        StatusBadge(state: .recording)
                        StatusBadge(state: .paused)
                        StatusBadge(state: .idle)
                    })
            },
            Component(
                name: "ChronoButtonStyle", states: ["primary", "glowing", "secondary", "destructive", "disabled"]
            ) {
                AnyView(
                    HStack(spacing: Spacing.lg) {
                        Button("Start") {}.buttonStyle(.chrono(.primary))
                        Button("Pause (Space)") {}.buttonStyle(.chrono(.primary, glowing: true))
                        Button("Stop & Commit ⌘⏎") {}.buttonStyle(.chrono(.secondary))
                        Button("Delete") {}.buttonStyle(.chrono(.destructive))
                        Button("Disabled") {}.buttonStyle(.chrono(.primary)).disabled(true)
                    }
                    .padding(.vertical, Spacing.lg))
            },
            Component(name: "ChronoSegmentedControl", states: ["first selected", "middle selected"]) {
                AnyView(
                    HStack(spacing: Spacing.xl) {
                        ChronoSegmentedControl("Grid size", selection: .constant(15), options: [15, 30, 60]) {
                            "\($0)m"
                        }
                        ChronoSegmentedControl(
                            "Range", selection: .constant("30D"), options: ["7D", "30D", "90D", "YTD"])
                    })
            },
            Component(name: "ChronoTextField", states: ["filled", "empty with prompt"]) {
                AnyView(
                    VStack(spacing: Spacing.md) {
                        ChronoTextField(
                            "Current focus item", text: .constant("Refactoring telemetry ingestion pipeline"))
                        ChronoTextField("New tag", text: .constant(""), prompt: "What are you working on?")
                    }
                    .frame(width: 520))
            },
        ]
    }

    // MARK: Labels

    static func themeName(_ id: ThemeID) -> String {
        switch id {
        case .obsidian: "Obsidian Chrono"
        case .tokyoNight: "Tokyo Night Storm"
        }
    }

    static func describe(_ style: ChronoTextStyle) -> String {
        let family = style.family == .jetBrainsMono ? "JetBrains Mono" : "Hanken Grotesk"
        var parts = ["\(family) \(Int(style.size)) \(style.weight.rawValue)"]
        if style.trackingEm != 0 { parts.append("tracking \(style.trackingEm) em") }
        if let lineHeight = style.lineHeight { parts.append("line \(lineHeight)") }
        if style.isUppercase { parts.append("uppercase") }
        if style.usesTabularFigures { parts.append("tabular") }
        return parts.joined(separator: " · ")
    }

    static func sample(for style: ChronoTextStyle) -> String {
        switch style.name {
        case "hero": "01:42:24"
        case "popoverClock": "01:42:24"
        case "metric": "05:24  68%"
        case "monoCaption": "14:18 – 16:00  1h 42m"
        case "label": "Elapsed time"
        default: "Refactoring telemetry ingestion pipeline"
        }
    }
}

#Preview("Gallery – Obsidian") {
    ScrollView { DesignGalleryView(theme: .obsidian) }
        .task { ChronoFonts.register() }
}

#Preview("Gallery – Tokyo Night") {
    ScrollView { DesignGalleryView(theme: .tokyoNight) }
        .task { ChronoFonts.register() }
}
