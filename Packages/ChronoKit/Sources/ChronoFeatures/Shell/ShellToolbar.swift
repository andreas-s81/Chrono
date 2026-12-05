import ChronoDesign
import SwiftUI

/// The main window's toolbar (spec "Toolbar"): the app name with the theme badge, New Log and the theme toggle.
struct ShellToolbar: ToolbarContent {
    let model: RootViewModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            HStack(spacing: Spacing.md) {
                Text(model.title)
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(model.theme.colors.textPrimary)
                ThemeBadge(theme: model.theme)
            }
            .padding(.horizontal, Spacing.md)
        }
        ToolbarItem(placement: .primaryAction) {
            // The ⌘N shortcut belongs to File › New Log Entry…; the button only shows it.
            Button {
                model.perform(.newEntry)
            } label: {
                HStack(spacing: Spacing.sm) {
                    Label("New Log", systemImage: "plus")
                    Keycap("⌘N")
                }
            }
            .buttonStyle(.chrono(.primary))
            .disabled(!model.isEnabled(.newEntry))
            .accessibilityLabel("New Log")
            .accessibilityHint("Command N")
            .accessibilityIdentifier("toolbar.newEntry")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task { await model.toggleTheme() }
            } label: {
                Image(systemName: "circle.lefthalf.filled")
            }
            .help("Switch theme")
            .accessibilityLabel("Switch theme")
            .accessibilityIdentifier("toolbar.themeToggle")
        }
    }
}

/// A small pill naming the active theme, tinted with its accent.
struct ThemeBadge: View {
    let theme: ChronoTheme

    var body: some View {
        let accent = theme.colors.accentPrimary
        Text(theme.id.badgeTitle)
            .chronoFont(.micro)
            .foregroundStyle(accent)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xxs)
            .background(accent.tintFill, in: Capsule())
            .overlay(Capsule().strokeBorder(accent.tintBorder, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(theme.id.badgeTitle)
            .accessibilityIdentifier("toolbar.themeBadge")
    }
}

extension ThemeID {
    /// The toolbar badge's text.
    public var badgeTitle: String {
        switch self {
        case .obsidian: "Obsidian"
        case .tokyoNight: "Tokyo Night Storm"
        }
    }

    /// The theme's full name, as View › Theme lists it.
    public var menuTitle: String {
        switch self {
        case .obsidian: "Obsidian Chrono"
        case .tokyoNight: "Tokyo Night Storm"
        }
    }
}
