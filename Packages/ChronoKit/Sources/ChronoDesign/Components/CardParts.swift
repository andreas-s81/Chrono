import SwiftUI

/// A settings card's heading (spec design-system, revision 3): symbol, title, subtitle and an optional control at the end, over a hairline.
public struct CardHeader<Trailing: View>: View {
    @Environment(\.chronoTheme) private var theme
    let symbol: String
    let title: String
    let subtitle: String
    let trailing: Trailing

    public init(symbol: String, title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        VStack(spacing: Spacing.lg) {
            HStack(spacing: Spacing.lg) {
                Image(systemName: symbol)
                    .foregroundStyle(theme.colors.accentPrimary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .chronoFont(.sectionHeader)
                        .foregroundStyle(theme.colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
                Spacer(minLength: Spacing.md)
                trailing
            }
            CardDivider()
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    public init(symbol: String, title: String, subtitle: String) {
        self.init(symbol: symbol, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// The hairline between a card's sections.
public struct CardDivider: View {
    private enum Layout {
        static let height: CGFloat = 1
    }

    @Environment(\.chronoTheme) private var theme

    public init() {}

    public var body: some View {
        Rectangle()
            .fill(theme.colors.borderSubtle)
            .frame(height: Layout.height)
            .accessibilityHidden(true)
    }
}

/// A row's title over its explanation, with a control at the end.
public struct SettingRow<Control: View>: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let detail: String
    let control: Control

    public init(title: String, detail: String, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    public var body: some View {
        HStack(spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(detail)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer(minLength: Spacing.md)
            control
        }
    }
}

/// A selectable tile with a label over a value: the day chips and the rhythm tiles.
public struct ChoiceTile: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let value: String
    let isSelected: Bool

    public init(title: String, value: String, isSelected: Bool) {
        self.title = title
        self.value = value
        self.isSelected = isSelected
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
        VStack(spacing: Spacing.xs) {
            Text(title)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
            Text(value)
                .chronoFont(.monoCaption)
                .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
        }
        .lineLimit(1)
        .padding(.vertical, Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(isSelected ? theme.colors.accentPrimary.tintFill : theme.colors.surfaceLow, in: shape)
        .overlay(shape.strokeBorder(isSelected ? theme.colors.accentPrimary : theme.colors.borderSubtle))
        .contentShape(shape)
    }
}
