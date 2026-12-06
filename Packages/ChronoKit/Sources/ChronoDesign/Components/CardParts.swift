import ChronoDesign
import SwiftUI

/// A card's heading: symbol, title, subtitle and an optional control at the end, over a hairline.
struct ScheduleCardHeader<Trailing: View>: View {
    @Environment(\.chronoTheme) private var theme
    let symbol: String
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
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
            ScheduleDivider()
        }
    }
}

extension ScheduleCardHeader where Trailing == EmptyView {
    init(symbol: String, title: String, subtitle: String) {
        self.init(symbol: symbol, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// The hairline between a card's sections.
struct ScheduleDivider: View {
    private enum Layout {
        static let height: CGFloat = 1
    }

    @Environment(\.chronoTheme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.colors.borderSubtle)
            .frame(height: Layout.height)
            .accessibilityHidden(true)
    }
}

/// A row's title over its explanation, with a control at the end.
struct ScheduleRow<Control: View>: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let detail: String
    @ViewBuilder var control: Control

    var body: some View {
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
struct ScheduleTile: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let value: String
    let isSelected: Bool

    var body: some View {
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
