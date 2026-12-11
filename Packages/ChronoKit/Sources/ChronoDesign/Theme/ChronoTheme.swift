/// The shipped themes. Saving the choice belongs to `app-shell`.
public enum ThemeID: String, CaseIterable, Codable, Sendable {
    case obsidian
    case tokyoNight
    case catppuccin
}

/// A complete theme. Components read it from the environment and never hard-code colours.
public struct ChronoTheme: Sendable, Equatable {
    public let id: ThemeID
    public let colors: ColorTokens

    /// Obsidian Chrono, the default.
    public static let obsidian = ChronoTheme(
        id: .obsidian,
        colors: ColorTokens(
            rgba: ColorValues(
                surfaceDim: RGBA(0x0c0d12),
                surfaceBase: RGBA(0x121318),
                surfaceLow: RGBA(0x1a1b20),
                surfaceContainer: RGBA(0x202127),
                surfaceHigh: RGBA(0x282930),
                accentPrimary: RGBA(0xff6b35),
                accentSecondary: RGBA(0xf9a03f),
                accentTertiary: RGBA(0x4ea8de),
                textPrimary: RGBA(0xf4f4f6),
                // Lightened from the design's #a2a3b0 for Apple's accessibility audit (spec Resolved Decision 7).
                textSecondary: RGBA(0xacadb9),
                // Lightened from the design's #626370 to pass WCAG AA (spec Resolved Decision 1).
                textMuted: RGBA(0x8e8f9c),
                borderSubtle: RGBA(0xffffff, alpha: 0.08),
                statusSuccess: RGBA(0x34d399),
                statusWarning: RGBA(0xfacc15),
                statusDanger: RGBA(0xf25f5c),
                // Dark text on accent fills: the theme's surfaceBase (spec Resolved Decision 2).
                onAccent: RGBA(0x121318)
            )
        )
    )

    /// Tokyo Night Storm.
    public static let tokyoNight = ChronoTheme(
        id: .tokyoNight,
        colors: ColorTokens(
            rgba: ColorValues(
                surfaceDim: RGBA(0x0a0d1b),
                surfaceBase: RGBA(0x0e1224),
                surfaceLow: RGBA(0x161b2d),
                surfaceContainer: RGBA(0x1f2335),
                surfaceHigh: RGBA(0x24283b),
                accentPrimary: RGBA(0x7aa2f7),
                accentSecondary: RGBA(0x7dcfff),
                accentTertiary: RGBA(0xbb9af7),
                textPrimary: RGBA(0xc0caf5),
                textSecondary: RGBA(0xa9b1d6),
                // Lightened from the design's #565f89 to pass WCAG AA (spec Resolved Decision 1).
                textMuted: RGBA(0x868eb3),
                borderSubtle: RGBA(0x34384c, alpha: 0.60),
                statusSuccess: RGBA(0x9ece6a),
                statusWarning: RGBA(0xe0af68),
                statusDanger: RGBA(0xf7768e),
                // Dark text on accent fills: the theme's surfaceBase (spec Resolved Decision 2).
                onAccent: RGBA(0x0e1224)
            )
        )
    )

    /// Catppuccin Mocha. Its colours come from the theme's `DESIGN.md` prose, not a token matrix (spec Resolved
    /// Decision 6).
    public static let catppuccin = ChronoTheme(
        id: .catppuccin,
        colors: ColorTokens(
            rgba: ColorValues(
                surfaceDim: RGBA(0x11111b),
                surfaceBase: RGBA(0x1e1e2e),
                surfaceLow: RGBA(0x181825),
                surfaceContainer: RGBA(0x313244),
                surfaceHigh: RGBA(0x45475a),
                accentPrimary: RGBA(0xcba6f7),
                accentSecondary: RGBA(0x89dceb),
                accentTertiary: RGBA(0xfab387),
                textPrimary: RGBA(0xcdd6f4),
                textSecondary: RGBA(0xbac2de),
                // Lightened from the design's #6c7086 to pass WCAG AA on surfaceHigh (spec Resolved Decision 6).
                textMuted: RGBA(0xaeb6d1),
                borderSubtle: RGBA(0x45475a),
                statusSuccess: RGBA(0xa6e3a1),
                statusWarning: RGBA(0xf9e2af),
                statusDanger: RGBA(0xf38ba8),
                // Dark text on accent fills: the theme's surfaceBase (spec Resolved Decision 2).
                onAccent: RGBA(0x1e1e2e)
            )
        )
    )

    public static func theme(for id: ThemeID) -> ChronoTheme {
        switch id {
        case .obsidian: .obsidian
        case .tokyoNight: .tokyoNight
        case .catppuccin: .catppuccin
        }
    }
}
