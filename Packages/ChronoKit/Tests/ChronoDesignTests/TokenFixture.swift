import ChronoDesign

/// The colour token table from `spec/SPEC-design-system.md`, written out channel by channel so it does not
/// depend on the hex parser under test. Keep it in sync with the spec (spec Boundaries, "Always").
enum TokenFixture {
    struct Row: Sendable {
        let name: String
        let obsidian: RGBA
        let tokyoNight: RGBA

        func value(for theme: ThemeID) -> RGBA {
            switch theme {
            case .obsidian: obsidian
            case .tokyoNight: tokyoNight
            }
        }
    }

    static let rows: [Row] = [
        row("surfaceDim", (0x0c, 0x0d, 0x12), (0x0a, 0x0d, 0x1b)),
        row("surfaceBase", (0x12, 0x13, 0x18), (0x0e, 0x12, 0x24)),
        row("surfaceLow", (0x1a, 0x1b, 0x20), (0x16, 0x1b, 0x2d)),
        row("surfaceContainer", (0x20, 0x21, 0x27), (0x1f, 0x23, 0x35)),
        row("surfaceHigh", (0x28, 0x29, 0x30), (0x24, 0x28, 0x3b)),
        row("accentPrimary", (0xff, 0x6b, 0x35), (0x7a, 0xa2, 0xf7)),
        row("accentSecondary", (0xf9, 0xa0, 0x3f), (0x7d, 0xcf, 0xff)),
        row("accentTertiary", (0x4e, 0xa8, 0xde), (0xbb, 0x9a, 0xf7)),
        row("textPrimary", (0xf4, 0xf4, 0xf6), (0xc0, 0xca, 0xf5)),
        row("textSecondary", (0xa2, 0xa3, 0xb0), (0xa9, 0xb1, 0xd6)),
        // ‡ lightened for WCAG AA (spec Resolved Decision 1).
        row("textMuted", (0x8e, 0x8f, 0x9c), (0x86, 0x8e, 0xb3)),
        Row(
            name: "borderSubtle",
            obsidian: RGBA(red: 255, green: 255, blue: 255, alpha: 0.08),
            tokyoNight: RGBA(red: 52, green: 56, blue: 76, alpha: 0.60)
        ),
        row("statusSuccess", (0x34, 0xd3, 0x99), (0x9e, 0xce, 0x6a)),
        row("statusWarning", (0xfa, 0xcc, 0x15), (0xe0, 0xaf, 0x68)),
        row("statusDanger", (0xf2, 0x5f, 0x5c), (0xf7, 0x76, 0x8e)),
        // ‡ onAccent is the theme's surfaceBase (spec Resolved Decision 2).
        row("onAccent", (0x12, 0x13, 0x18), (0x0e, 0x12, 0x24)),
    ]

    /// The 8 tag colour presets, as the spec lists them.
    static let tagPalette = [
        "#ff6b35", "#f9a03f", "#4ea8de", "#7dcfff", "#7aa2f7", "#bb9af7", "#2ec4b6", "#f7768e",
    ]

    private static func row(
        _ name: String, _ obsidian: (UInt8, UInt8, UInt8), _ tokyoNight: (UInt8, UInt8, UInt8)
    ) -> Row {
        Row(
            name: name,
            obsidian: RGBA(red: obsidian.0, green: obsidian.1, blue: obsidian.2),
            tokyoNight: RGBA(red: tokyoNight.0, green: tokyoNight.1, blue: tokyoNight.2)
        )
    }
}
