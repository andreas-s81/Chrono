import SwiftUI

/// A search input in a recessed well with a magnifier and an optional shortcut keycap, such as "Filter tags…"
/// (spec revision 2). For the toolbar's "Quick search or command… ⌘K", which only opens the command palette, use
/// `ChronoSearchField.button(_:shortcut:action:)`: it looks the same but is a button.
public struct ChronoSearchField: View {
    @Environment(\.chronoTheme) private var theme
    @FocusState private var isFocused: Bool
    @Binding private var text: String
    /// What VoiceOver calls the field, such as "Filter tags".
    public let label: String
    private let prompt: String?
    private let shortcut: String?

    public init(_ label: String, text: Binding<String>, prompt: String? = nil, shortcut: String? = nil) {
        self.label = label
        self._text = text
        self.prompt = prompt
        self.shortcut = shortcut
    }

    /// A button that looks like the search field and runs `action`, for a field that opens something else.
    public static func button(_ prompt: String, shortcut: String? = nil, action: @escaping () -> Void)
        -> ChronoSearchLauncher
    {
        ChronoSearchLauncher(prompt, shortcut: shortcut, action: action)
    }

    public var body: some View {
        SearchWell(isFocused: isFocused, shortcut: shortcut) {
            TextField(label, text: $text, prompt: prompt.map { Text($0).foregroundStyle(theme.colors.textMuted) })
                .textFieldStyle(.plain)
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textPrimary)
                .focused($isFocused)
                .focusEffectDisabled()
        }
        .accessibilityLabel(label)
    }
}

/// The toolbar's search launcher: the search well as a button. VoiceOver reads the prompt as the label and the
/// shortcut as the hint.
public struct ChronoSearchLauncher: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    /// The placeholder text, also the accessibility label.
    public let prompt: String
    /// The keycap shown at the trailing edge, such as `⌘K`.
    public let shortcut: String?
    private let action: () -> Void

    public init(_ prompt: String, shortcut: String? = nil, action: @escaping () -> Void) {
        self.prompt = prompt
        self.shortcut = shortcut
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            SearchWell(isFocused: false, shortcut: shortcut) {
                Text(prompt)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .accessibilityLabel(prompt)
        .accessibilityHint(shortcut.map { Keycap($0).accessibilityText } ?? "")
    }
}

/// The recessed well both search views draw: magnifier, content, optional keycap.
private struct SearchWell<Content: View>: View {
    @Environment(\.chronoTheme) private var theme
    let isFocused: Bool
    let shortcut: String?
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        let border = theme.colors[dynamicMember: ChronoTextField.borderToken(isFocused: isFocused)]
        HStack(spacing: Spacing.md) {
            Image(systemName: DesignSymbol.search)
                .foregroundStyle(theme.colors.textMuted)
                .accessibilityHidden(true)
            content
            if let shortcut {
                Keycap(shortcut)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background(theme.colors.surfaceBase, in: shape)
        .overlay(
            shape.strokeBorder(
                border, lineWidth: isFocused ? ChronoTextField.focusRingWidth : ChronoTextField.borderWidth)
        )
        .contentShape(shape)
    }
}

#Preview("ChronoSearchField") {
    @Previewable @State var filter = ""
    ThemePreviews {
        ChronoSearchField.button("Quick search or command…", shortcut: "⌘K") {}
            .frame(width: 300)
        ChronoSearchField("Filter tags", text: $filter, prompt: "Filter tags…")
            .frame(width: 300)
    }
}
