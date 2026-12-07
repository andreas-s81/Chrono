import SwiftUI

/// A single-line input in a recessed well: `surfaceBase` fill with a subtle border that turns into an accent ring
/// when focused (spec revision 2, "Adopted" 3). The title is the accessibility label; the prompt shows while the
/// field is empty.
public struct ChronoTextField: View {
    /// The border's width, unfocused and focused.
    public static let borderWidth: CGFloat = 1
    public static let focusRingWidth: CGFloat = 2

    @Environment(\.chronoTheme) private var theme
    @FocusState private var isFocused: Bool
    @Binding private var text: String
    /// What VoiceOver calls the field, such as "Current work item".
    public let label: String
    private let prompt: String?
    private let focusChanged: (Bool) -> Void

    /// `focusChanged` hears the field gain and lose focus, for a value stored only when typing is done.
    public init(
        _ label: String, text: Binding<String>, prompt: String? = nil, focusChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.label = label
        self._text = text
        self.prompt = prompt
        self.focusChanged = focusChanged
    }

    /// The border's token: the accent while focused.
    public static func borderToken(isFocused: Bool) -> KeyPath<ColorValues, RGBA> {
        isFocused ? \.accentPrimary : \.borderSubtle
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        TextField(label, text: $text, prompt: prompt.map { Text($0).foregroundStyle(theme.colors.textMuted) })
            .textFieldStyle(.plain)
            .chronoFont(.body)
            .foregroundStyle(theme.colors.textPrimary)
            .focused($isFocused)
            .onChange(of: isFocused) { focusChanged(isFocused) }
            .focusEffectDisabled()
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(theme.colors.surfaceBase, in: shape)
            .overlay(
                shape.strokeBorder(
                    theme.colors[dynamicMember: Self.borderToken(isFocused: isFocused)],
                    lineWidth: isFocused ? Self.focusRingWidth : Self.borderWidth)
            )
            .accessibilityLabel(label)
    }
}

#Preview("ChronoTextField") {
    @Previewable @State var title = "Refactoring telemetry ingestion pipeline"
    @Previewable @State var empty = ""
    ThemePreviews {
        ChronoTextField("Current work item", text: $title)
        ChronoTextField("New tag", text: $empty, prompt: "What are you working on?")
    }
    .frame(width: 900)
}
