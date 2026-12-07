import ChronoCore
import ChronoDesign
import SwiftUI

/// The screen's measures, named (NFR MN2). Outside the views so both can read them.
private enum AppearanceLayout {
    static let cardMinWidth: CGFloat = 180
    static let swatchHeight: CGFloat = 96
    static let restBorder: CGFloat = 1
    static let selectedBorder: CGFloat = 2
    static let accentBarSize = CGSize(width: 48, height: 8)
    static let textBarSize = CGSize(width: 72, height: 6)
    static let dotSize: CGFloat = 8
}

/// The Appearance card on Settings' General tab (spec app-shell resolved decision 8): the themes as named cards, each
/// previewed in its own colours. Choosing one applies and saves it at once, through the same `RootViewModel` call as
/// View › Theme. The shell owns it, because the theme is the shell's own state; the composition root hands it to the
/// Settings screen.
public struct AppearanceCard: View {
    private let model: RootViewModel

    public init(model: RootViewModel) {
        self.model = model
    }

    public var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                CardHeader(
                    symbol: ShellSymbol.appearance, title: ShellStrings.appearance,
                    subtitle: ShellStrings.appearanceSubtitle)
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: AppearanceLayout.cardMinWidth), spacing: Spacing.lg)],
                    alignment: .leading, spacing: Spacing.lg
                ) {
                    ForEach(AppearanceTheme.allCases, id: \.self) { choice in
                        ThemeCard(choice: choice, isSelected: choice == model.theme) {
                            Task { await model.choose(choice) }
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(ShellStrings.themeMenu)
            }
        }
    }
}

/// One theme: a preview drawn in that theme's own tokens, its name, and a check when it is the current one. The
/// card itself is drawn in the current theme, so it reads like the rest of the window.
private struct ThemeCard: View {
    @Environment(\.chronoTheme) private var current
    let choice: AppearanceTheme
    let isSelected: Bool
    let choose: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
        Button(action: choose) {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ThemeSwatch(colors: choice.design.colors)
                HStack {
                    Text(choice.menuTitle)
                        .chronoFont(.bodyEmphasis)
                        .foregroundStyle(current.colors.textPrimary)
                    Spacer()
                    if isSelected {
                        Image(systemName: ShellSymbol.themeSelected)
                            .foregroundStyle(current.colors.accentPrimary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(Spacing.lg)
            .background(current.colors.surfaceContainer, in: shape)
            .overlay(
                shape.strokeBorder(
                    isSelected ? current.colors.accentPrimary : current.colors.borderSubtle,
                    lineWidth: isSelected ? AppearanceLayout.selectedBorder : AppearanceLayout.restBorder)
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.menuTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(ShellAccessibilityID.themeCard(choice))
    }
}

/// A miniature window in one theme's tokens: canvas, a card on it, text lines, the accent and the status colours.
private struct ThemeSwatch: View {
    let colors: ColorTokens

    var body: some View {
        let canvas = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        let card = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        VStack(alignment: .leading, spacing: Spacing.md) {
            Capsule().fill(colors.accentPrimary)
                .frame(width: AppearanceLayout.accentBarSize.width, height: AppearanceLayout.accentBarSize.height)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Capsule().fill(colors.textPrimary)
                    .frame(width: AppearanceLayout.textBarSize.width, height: AppearanceLayout.textBarSize.height)
                Capsule().fill(colors.textMuted)
                    .frame(width: AppearanceLayout.textBarSize.width, height: AppearanceLayout.textBarSize.height)
                HStack(spacing: Spacing.sm) {
                    ForEach([colors.accentSecondary, colors.accentTertiary, colors.statusSuccess], id: \.self) {
                        Circle().fill($0).frame(width: AppearanceLayout.dotSize, height: AppearanceLayout.dotSize)
                    }
                }
            }
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.surfaceContainer, in: card)
            .overlay(card.strokeBorder(colors.borderSubtle, lineWidth: AppearanceLayout.restBorder))
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: AppearanceLayout.swatchHeight, alignment: .topLeading)
        .background(colors.surfaceBase, in: canvas)
        .accessibilityHidden(true)
    }
}
