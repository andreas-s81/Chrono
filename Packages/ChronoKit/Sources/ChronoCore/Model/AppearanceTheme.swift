/// The theme the user chose, as stored under `appearance.theme` (spec app-shell). What a theme looks like is
/// design-system's `ChronoTheme`; ChronoFeatures' views map one to the other. The raw values match design-system's
/// `ThemeID`, so a stored choice reads back as the same theme.
public enum AppearanceTheme: String, CaseIterable, Codable, Sendable {
    case obsidian
    case tokyoNight
    case catppuccin
}
