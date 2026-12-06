import ChronoDesign
import SwiftUI

/// The tags of the entries shown, with their time; one click dims the rest (spec timeline D14).
struct TimelineLegend: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    var body: some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        HStack(spacing: Spacing.md) {
            ScrollView(.horizontal) {
                HStack(spacing: Spacing.md) {
                    ForEach(model.legend) { item in
                        chip(item, time: format.hours(item.duration))
                    }
                }
            }
            .scrollIndicators(.hidden)
            if model.scope != .month {
                Text(TimelineStrings.inspectHint)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .lineLimit(1)
            }
        }
    }

    private func chip(_ item: LegendItem, time: String) -> some View {
        let isChosen = model.filter == item.tag.id
        return Button {
            model.toggleFilter(item.tag.id)
        } label: {
            HStack(spacing: Spacing.sm) {
                ColorDot(colorHex: item.tag.colorHex)
                Text(item.tag.name).chronoFont(.caption)
                Text(time).chronoFont(.monoCaption)
            }
            .foregroundStyle(theme.colors.textPrimary)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            .background(isChosen ? theme.colors.surfaceHigh : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(isChosen ? theme.colors.accentPrimary : theme.colors.borderSubtle))
        }
        .buttonStyle(.plain)
        .accessibilityLabel([item.tag.name, time].joined(separator: ", "))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(TimelineAccessibilityID.legendTag)
    }
}
