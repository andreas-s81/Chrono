import SwiftUI

extension EnvironmentValues {
    /// The current Chrono theme. Components read only this, never a hard-coded theme.
    @Entry public var chronoTheme: ChronoTheme = .obsidian
}

extension View {
    /// Injects the theme, forces dark appearance (both themes are dark, so native controls must not mix
    /// in light mode) and tints controls with the theme's `accentPrimary`.
    public func chronoTheme(_ theme: ChronoTheme) -> some View {
        environment(\.chronoTheme, theme)
            .preferredColorScheme(.dark)
            .tint(theme.colors.accentPrimary)
    }
}
