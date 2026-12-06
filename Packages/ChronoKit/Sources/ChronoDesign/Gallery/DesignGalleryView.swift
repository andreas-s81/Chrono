import SwiftUI

/// Every token, text style and component in one theme, for review against the designs.
/// `make gallery` renders it for both themes to `build/gallery/`.
public struct DesignGalleryView: View {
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
        .frame(width: GalleryLayout.width, alignment: .leading)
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
        let columns = GalleryLayout.tokenColumns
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
                .frame(width: GalleryLayout.swatch.width, height: GalleryLayout.swatch.height)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(token.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                Text(token.rgba.hexString).chronoFont(.monoCaption).foregroundStyle(theme.colors.textSecondary)
            }
        }
        .frame(width: GalleryLayout.swatchColumnWidth, alignment: .leading)
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ForEach(Self.styles, id: \.name) { style in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(style.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                        Text(Self.describe(style)).chronoFont(.monoCaption).foregroundStyle(theme.colors.textMuted)
                    }
                    .frame(width: GalleryLayout.labelColumnWidth, alignment: .leading)
                    Text(Self.sample(for: style))
                        .chronoFont(style)
                        .foregroundStyle(theme.colors.textPrimary)
                }
            }
        }
    }

    private var components: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            ForEach(Self.components) { component in
                HStack(alignment: .top, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(component.name).chronoFont(.bodyEmphasis).foregroundStyle(theme.colors.textPrimary)
                        Text(component.states.joined(separator: " · "))
                            .chronoFont(.caption)
                            .foregroundStyle(theme.colors.textMuted)
                    }
                    .frame(width: GalleryLayout.labelColumnWidth, alignment: .leading)
                    component.content
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: Content model

    /// Every component, in spec order. The view draws exactly this list.
    static var components: [GalleryComponent] { GalleryComponent.allCases }

    // MARK: Labels

    static func themeName(_ id: ThemeID) -> String {
        switch id {
        case .obsidian: "Obsidian Chrono"
        case .tokyoNight: "Tokyo Night Storm"
        case .catppuccin: "Catppuccin Mocha"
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

#Preview("Gallery – Catppuccin") {
    ScrollView { DesignGalleryView(theme: .catppuccin) }
        .task { ChronoFonts.register() }
}
