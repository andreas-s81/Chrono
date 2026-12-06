import SwiftUI

/// A row of segments with one selected in `accentPrimary` (`15m · 30m · 60m`, `7D · 30D · 90D · YTD`).
/// Click a segment, or focus the control and use ← and →. VoiceOver sees a labelled group of buttons, one selected.
public struct ChronoSegmentedControl<Option: Hashable>: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool
    @Binding private var selection: Option
    private let options: [Option]
    /// What VoiceOver calls the control, such as "Grid size".
    public let label: String
    /// The visible text for each option.
    public let title: (Option) -> String

    public init(
        _ label: String, selection: Binding<Option>, options: [Option],
        title: @escaping (Option) -> String = { String(describing: $0) }
    ) {
        self.label = label
        self._selection = selection
        self.options = options
        self.title = title
    }

    /// The option `offset` steps from `selection`, stopping at either end. A selection that isn't in
    /// `options` moves to the first option; with no options it stays as it is.
    public static func moved(_ selection: Option, by offset: Int, in options: [Option]) -> Option {
        guard let index = options.firstIndex(of: selection) else { return options.first ?? selection }
        return options[min(max(index + offset, 0), options.count - 1)]
    }

    public var body: some View {
        let container = RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
        HStack(spacing: Spacing.xs) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(Spacing.xs)
        .background(theme.colors.surfaceLow, in: container)
        .overlay(
            container.strokeBorder(
                isFocused ? theme.colors.accentPrimary : theme.colors.borderSubtle, lineWidth: isFocused ? 2 : 1)
        )
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { select(Self.moved(selection, by: -1, in: options)) }
        .onKeyPress(.rightArrow) { select(Self.moved(selection, by: 1, in: options)) }
        // The segments are buttons that say which is chosen, in a labelled group. (A picker standing in for them put
        // its own radio buttons where the drawn ones are not, so a click on one landed on another.)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func segment(_ option: Option) -> some View {
        let isSelected = option == selection
        return Button {
            _ = select(option)
        } label: {
            Text(title(option))
                .chronoFont(isSelected ? .bodyEmphasis : .body)
                .foregroundStyle(isSelected ? theme.colors.onAccent : theme.colors.textSecondary)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                            .fill(theme.colors.accentPrimary)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select(_ option: Option) -> KeyPress.Result {
        withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { selection = option }
        return .handled
    }
}

#Preview("ChronoSegmentedControl") {
    @Previewable @State var grid = 15
    @Previewable @State var range = "7D"
    ThemePreviews {
        ChronoSegmentedControl("Grid size", selection: $grid, options: [15, 30, 60]) { "\($0)m" }
        ChronoSegmentedControl("Range", selection: $range, options: ["7D", "30D", "90D", "YTD"])
    }
}
