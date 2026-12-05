import SwiftUI

/// A centred placeholder: an SF Symbol, a title and a short message.
public struct EmptyState: View {
    @Environment(\.chronoTheme) private var theme
    private let symbol: String
    private let title: String
    private let message: String

    public init(symbol: String, title: String, message: String) {
        self.symbol = symbol
        self.title = title
        self.message = message
    }

    /// What VoiceOver reads. The symbol is decoration.
    public var accessibilityText: String { "\(title). \(message)" }

    public var body: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(theme.colors.textMuted)
                .padding(.bottom, Spacing.xs)
            Text(title)
                .chronoFont(.sectionHeader)
                .foregroundStyle(theme.colors.textPrimary)
            Text(message)
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textMuted)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.huge)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isStaticText)
    }
}

#Preview("EmptyState") {
    ThemePreviews {
        EmptyState(symbol: "tray", title: "No entries yet", message: "Start a timer to log your first block.")
    }
    .frame(width: 900)
}
