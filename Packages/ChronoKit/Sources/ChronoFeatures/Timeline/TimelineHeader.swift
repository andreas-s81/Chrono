import ChronoCore
import ChronoDesign
import SwiftUI

/// Date navigation, Day/Week/Month, grid size and Add Entry (spec timeline D4, D20).
struct TimelineHeader: View {
    private enum Layout {
        static let titleWidth: CGFloat = 210
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    var body: some View {
        // One row where it fits, otherwise two.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.lg) {
                navigation
                Spacer(minLength: Spacing.md)
                options
            }
            VStack(alignment: .leading, spacing: Spacing.md) {
                navigation
                options
            }
        }
    }

    private var navigation: some View {
        let format = TimelineFormat(locale: locale, calendar: model.calendar)
        return HStack(spacing: Spacing.md) {
            Button(TimelineStrings.previous, systemImage: TimelineSymbol.previous) { model.move(by: -1) }
                .buttonStyle(.chronoIcon())
                .keyboardShortcut("[")
                .accessibilityIdentifier(TimelineAccessibilityID.previous)
            Text(format.title(model.scope, days: model.days))
                .chronoFont(.bodyEmphasis)
                .foregroundStyle(theme.colors.textPrimary)
                .frame(minWidth: Layout.titleWidth)
                .accessibilityAddTraits(.isHeader)
            Button(TimelineStrings.next, systemImage: TimelineSymbol.next) { model.move(by: 1) }
                .buttonStyle(.chronoIcon())
                .keyboardShortcut("]")
                .accessibilityIdentifier(TimelineAccessibilityID.next)
            Button(TimelineStrings.today) { model.goToToday() }
                .buttonStyle(ChronoButtonStyle(.secondary))
                .accessibilityIdentifier(TimelineAccessibilityID.today)
        }
        .fixedSize()
    }

    private var options: some View {
        HStack(spacing: Spacing.lg) {
            ChronoSegmentedControl(
                SharedStrings.view,
                selection: Binding(get: { model.scope }, set: { model.show($0) }),
                options: TimelineScope.allCases, title: TimelineStrings.scope
            )
            .accessibilityIdentifier(TimelineAccessibilityID.scope)
            if model.scope != .month {
                ChronoSegmentedControl(
                    TimelineStrings.gridSize,
                    selection: Binding(get: { model.zoomStep }, set: { model.zoomStep = $0 }),
                    options: TimelineLimits.zoomSteps,
                    title: { Duration.minutes($0).formatted(DurationFormat.compactMinutes.locale(locale)) })
            }
            Button {
                model.presentNewEntry()
            } label: {
                Label(TimelineStrings.addEntry, systemImage: TimelineSymbol.add)
            }
            .buttonStyle(ChronoButtonStyle(.primary))
            .disabled(!model.canAddEntry)
            .accessibilityIdentifier(TimelineAccessibilityID.addEntry)
        }
        .fixedSize()
    }
}
