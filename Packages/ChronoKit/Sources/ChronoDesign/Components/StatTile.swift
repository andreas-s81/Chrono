import SwiftUI

/// A KPI card: a caption title, a large mono value with optional trailing text, and an optional footer
/// such as a progress bar or dashes ("Logged Today  05:24  / 8h 00m").
public struct StatTile<Footer: View>: View {
    @Environment(\.chronoTheme) private var theme
    private let title: String
    private let value: String
    private let trailing: String?
    private let footer: Footer

    public init(title: String, value: String, trailing: String? = nil, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.value = value
        self.trailing = trailing
        self.footer = footer()
    }

    /// What VoiceOver reads: title, then value and trailing text.
    public var accessibilityText: String {
        [title, [value, trailing].compactMap(\.self).joined(separator: " ")].joined(separator: ", ")
    }

    public var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                // The title and value are one element. The footer keeps its own (a progress indicator, a note): one
                // element over the whole tile would hide those, and the contrast audit would judge them as text.
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                    HStack(alignment: .firstTextBaseline) {
                        Text(value)
                            .chronoFont(.metric)
                            .foregroundStyle(theme.colors.textPrimary)
                        Spacer(minLength: Spacing.md)
                        if let trailing {
                            Text(trailing)
                                .chronoFont(.monoCaption)
                                .foregroundStyle(theme.colors.textMuted)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText)
                .accessibilityAddTraits(.isStaticText)
                footer
                    .padding(.top, Spacing.sm)
            }
        }
    }
}

extension StatTile where Footer == EmptyView {
    public init(title: String, value: String, trailing: String? = nil) {
        self.init(title: title, value: value, trailing: trailing) { EmptyView() }
    }
}

#Preview("StatTile") {
    ThemePreviews {
        HStack(spacing: Spacing.xl) {
            StatTile(title: "Logged Today", value: "05:24", trailing: "/ 8h 00m")
            StatTile(title: "Focus Sessions", value: "4", trailing: "completed") {
                SegmentedDashes(filled: 4, total: 5, label: "Focus sessions")
            }
            StatTile(title: "Daily Target (68%)", value: "68%", trailing: "2h 36m left") {
                ChronoProgressBar(fraction: 0.68, label: "Daily target")
            }
        }
        .frame(width: 720)
    }
}
