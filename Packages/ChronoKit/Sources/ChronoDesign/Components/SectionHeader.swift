import SwiftUI

/// A section title in label style, with an optional entry-count pill and trailing note
/// ("TODAY'S TIMELINE LOG  5 entries          Afternoon Block: 3h 04m").
public struct SectionHeader: View {
    @Environment(\.chronoTheme) private var theme
    private let title: String
    private let count: Int?
    private let trailing: String?

    public init(title: String, count: Int? = nil, trailing: String? = nil) {
        self.title = title
        self.count = count
        self.trailing = trailing
    }

    /// "5 entries", "1 entry", or `nil` without a count.
    public var countText: String? {
        count.map { $0 == 1 ? "1 entry" : "\($0) entries" }
    }

    /// What VoiceOver reads for the title and count.
    public var accessibilityText: String {
        [title, countText].compactMap(\.self).joined(separator: ", ")
    }

    public var body: some View {
        HStack(spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                Text(title)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                if let countText {
                    Text(countText)
                        .chronoFont(.micro)
                        .foregroundStyle(theme.colors.textSecondary)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.xxs)
                        .background(theme.colors.surfaceHigh, in: Capsule())
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Spacing.md)
            if let trailing {
                Text(trailing)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textMuted)
            }
        }
    }
}

#Preview("SectionHeader") {
    ThemePreviews {
        SectionHeader(title: "Today's Timeline Log", count: 5, trailing: "Afternoon Block: 3h 04m")
        SectionHeader(title: "Tags", count: 1)
        SectionHeader(title: "Weekly Summary")
    }
    .frame(width: 900)
}
