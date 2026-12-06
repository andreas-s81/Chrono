import ChronoCore
import ChronoDesign

/// Where the user's choice (ChronoCore) meets the design system: view models hold an `AppearanceTheme`, views draw
/// its `ChronoTheme` (foundation resolved decision 9). Both switches are exhaustive, so a theme added on one side
/// only doesn't compile.
extension AppearanceTheme {
    /// The design-system theme that draws this choice.
    var design: ChronoTheme { .theme(for: designID) }

    var designID: ThemeID {
        switch self {
        case .obsidian: .obsidian
        case .tokyoNight: .tokyoNight
        case .catppuccin: .catppuccin
        }
    }

    /// The theme's full name, as View › Theme lists it and the theme toggle reads it.
    public var menuTitle: String {
        switch self {
        case .obsidian: ShellStrings.obsidianChrono
        case .tokyoNight: ShellStrings.tokyoNightStorm
        case .catppuccin: ShellStrings.catppuccinMocha
        }
    }
}

extension ThemeID {
    /// The user's choice this design-system theme stands for.
    var appearance: AppearanceTheme {
        switch self {
        case .obsidian: .obsidian
        case .tokyoNight: .tokyoNight
        case .catppuccin: .catppuccin
        }
    }
}
