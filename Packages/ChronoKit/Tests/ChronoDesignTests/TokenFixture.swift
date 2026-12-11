import ChronoDesign

/// The colour token table from `spec/SPEC-design-system.md`, written out channel by channel so it does not
/// depend on the hex parser under test. Keep it in sync with the spec (spec Boundaries, "Always").
enum TokenFixture {
    struct Row: Sendable {
        let name: String
        let obsidian: RGBA
        let tokyoNight: RGBA
        let catppuccin: RGBA

        func value(for theme: ThemeID) -> RGBA {
            switch theme {
            case .obsidian: obsidian
            case .tokyoNight: tokyoNight
            case .catppuccin: catppuccin
            }
        }
    }

    static let rows: [Row] = [
        row("surfaceDim", (0x0c, 0x0d, 0x12), (0x0a, 0x0d, 0x1b), (0x11, 0x11, 0x1b)),
        row("surfaceBase", (0x12, 0x13, 0x18), (0x0e, 0x12, 0x24), (0x1e, 0x1e, 0x2e)),
        row("surfaceLow", (0x1a, 0x1b, 0x20), (0x16, 0x1b, 0x2d), (0x18, 0x18, 0x25)),
        row("surfaceContainer", (0x20, 0x21, 0x27), (0x1f, 0x23, 0x35), (0x31, 0x32, 0x44)),
        row("surfaceHigh", (0x28, 0x29, 0x30), (0x24, 0x28, 0x3b), (0x45, 0x47, 0x5a)),
        row("accentPrimary", (0xff, 0x6b, 0x35), (0x7a, 0xa2, 0xf7), (0xcb, 0xa6, 0xf7)),
        row("accentSecondary", (0xf9, 0xa0, 0x3f), (0x7d, 0xcf, 0xff), (0x89, 0xdc, 0xeb)),
        row("accentTertiary", (0x4e, 0xa8, 0xde), (0xbb, 0x9a, 0xf7), (0xfa, 0xb3, 0x87)),
        row("textPrimary", (0xf4, 0xf4, 0xf6), (0xc0, 0xca, 0xf5), (0xcd, 0xd6, 0xf4)),
        row("textSecondary", (0xac, 0xad, 0xb9), (0xa9, 0xb1, 0xd6), (0xba, 0xc2, 0xde)),
        // ‡ lightened for WCAG AA (spec Resolved Decision 1).
        row("textMuted", (0x8e, 0x8f, 0x9c), (0x86, 0x8e, 0xb3), (0xae, 0xb6, 0xd1)),
        Row(
            name: "borderSubtle",
            obsidian: RGBA(red: 255, green: 255, blue: 255, alpha: 0.08),
            tokyoNight: RGBA(red: 52, green: 56, blue: 76, alpha: 0.60),
            catppuccin: RGBA(red: 0x45, green: 0x47, blue: 0x5a)
        ),
        row("statusSuccess", (0x34, 0xd3, 0x99), (0x9e, 0xce, 0x6a), (0xa6, 0xe3, 0xa1)),
        row("statusWarning", (0xfa, 0xcc, 0x15), (0xe0, 0xaf, 0x68), (0xf9, 0xe2, 0xaf)),
        row("statusDanger", (0xf2, 0x5f, 0x5c), (0xf7, 0x76, 0x8e), (0xf3, 0x8b, 0xa8)),
        // ‡ onAccent is the theme's surfaceBase (spec Resolved Decision 2).
        row("onAccent", (0x12, 0x13, 0x18), (0x0e, 0x12, 0x24), (0x1e, 0x1e, 0x2e)),
    ]

    /// The 8 tag colour presets, as the spec lists them.
    static let tagPalette = [
        "#ff6b35", "#f9a03f", "#4ea8de", "#7dcfff", "#7aa2f7", "#bb9af7", "#2ec4b6", "#f7768e",
    ]

    private static func row(
        _ name: String, _ obsidian: (UInt8, UInt8, UInt8), _ tokyoNight: (UInt8, UInt8, UInt8),
        _ catppuccin: (UInt8, UInt8, UInt8)
    ) -> Row {
        Row(
            name: name,
            obsidian: RGBA(red: obsidian.0, green: obsidian.1, blue: obsidian.2),
            tokyoNight: RGBA(red: tokyoNight.0, green: tokyoNight.1, blue: tokyoNight.2),
            catppuccin: RGBA(red: catppuccin.0, green: catppuccin.1, blue: catppuccin.2)
        )
    }
}
