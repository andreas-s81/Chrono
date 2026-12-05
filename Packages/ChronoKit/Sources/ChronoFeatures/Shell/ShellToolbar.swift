import ChronoCore
import ChronoDesign
import SwiftUI

/// The main window's toolbar (spec "Toolbar"): today's date and the ⌘K search launcher on the leading side; the
/// quick-start hint slot and the theme toggle on the trailing side.
struct ShellToolbar: ToolbarContent {
    let model: RootViewModel
    let quickStartHint: (() -> AnyView)?

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            TodayLabel()
        }
        ToolbarItem(placement: .navigation) {
            ChronoSearchField.button(ShellStrings.searchPrompt, shortcut: ShellAction.openCommandPalette.keycap) {
                model.perform(.openCommandPalette)
            }
            .frame(width: ToolbarLayout.searchWidth)
            .disabled(!model.isEnabled(.openCommandPalette))
            .accessibilityIdentifier(ShellAccessibilityID.search)
        }
        if let quickStartHint {
            ToolbarItem(placement: .primaryAction) {
                quickStartHint()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(ShellAccessibilityID.quickStartHint)
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(ShellStrings.switchTheme, systemImage: ShellSymbol.themeToggle) {
                Task { await model.toggleTheme() }
            }
            .buttonStyle(.chronoIcon())
            .help(ShellStrings.switchTheme)
            .accessibilityValue(model.theme.id.menuTitle)
            .accessibilityIdentifier(ShellAccessibilityID.themeToggle)
        }
    }
}

/// "Today, Oct 24", refreshed every minute so it turns over at midnight. The date comes from the injected clock
/// and calendar; `TimelineView` only says when to look again.
struct TodayLabel: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.timeSource) private var time
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        TimelineView(.everyMinute) { _ in
            Label(TodayTitle.text(for: time.now, calendar: calendar, locale: locale), systemImage: ShellSymbol.date)
                .chronoFont(.bodyEmphasis)
                .foregroundStyle(theme.colors.textPrimary)
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, Spacing.md)
                .accessibilityIdentifier(ShellAccessibilityID.date)
        }
    }
}

/// The toolbar's date text.
public enum TodayTitle {
    /// "Today, Oct 24" for `date` in `calendar`'s time zone, month and day in `locale`'s format.
    public static func text(for date: Date, calendar: Calendar, locale: Locale) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()
        return ShellStrings.today(date.formatted(style))
    }
}

extension ThemeID {
    /// The theme's full name, as View › Theme lists it and the theme toggle reads it.
    public var menuTitle: String {
        switch self {
        case .obsidian: ShellStrings.obsidianChrono
        case .tokyoNight: ShellStrings.tokyoNightStorm
        }
    }
}
