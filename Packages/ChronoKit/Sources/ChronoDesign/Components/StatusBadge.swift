import SwiftUI

/// The timer state as a tinted capsule with a dot and uppercase text ("● RECORDING ACTIVE"). The dot
/// pulses while recording, unless Reduce Motion is on or its window can't be seen.
public struct StatusBadge: View {
    public enum State: Sendable, CaseIterable {
        case recording
        case paused
        case idle

        /// The text, shown uppercased by the label style.
        public var title: String {
            switch self {
            case .recording: DesignStrings.recordingActive
            case .paused: DesignStrings.timerPaused
            case .idle: DesignStrings.idle
            }
        }

        /// The token the badge is tinted with.
        public var colorToken: KeyPath<ColorValues, RGBA> {
            switch self {
            case .recording: \.accentPrimary
            case .paused: \.statusWarning
            case .idle: \.textMuted
            }
        }

        /// How far the text moves from the state's colour toward `textPrimary`. The colours on their own tints fall
        /// short of the 4.5:1 the accessibility audit requires of small text (the accent is 4.1:1), and the muted
        /// one by more.
        var textLift: Double {
            switch self {
            case .recording, .paused: 0.3
            case .idle: 0.6
            }
        }

        /// Only a recording badge pulses, and never with Reduce Motion on.
        public func shouldPulse(reduceMotion: Bool) -> Bool {
            self == .recording && !reduceMotion
        }

        /// The dot's animation, or `nil` when it stays still.
        public func pulseAnimation(reduceMotion: Bool) -> Animation? {
            shouldPulse(reduceMotion: reduceMotion) ? Motion.animation(Motion.pulseDot, reduceMotion: false) : nil
        }
    }

    /// The diameter of the state dot.
    public static let dotDiameter: CGFloat = 8

    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @SwiftUI.State private var isOnScreen = true
    private let state: State

    public init(state: State) {
        self.state = state
    }

    /// What VoiceOver reads.
    public var accessibilityText: String { state.title }

    public var body: some View {
        let color = theme.colors[dynamicMember: state.colorToken]
        let text = color.mix(with: theme.colors.textPrimary, by: state.textLift)
        HStack(spacing: Spacing.md) {
            // Two different views, so that stopping the pulse removes the looping animation altogether.
            Group {
                if state.shouldPulse(reduceMotion: reduceMotion) && isOnScreen {
                    PulsingDot(color: color, animation: state.pulseAnimation(reduceMotion: reduceMotion))
                } else {
                    // The idle dot takes the text's colour: in its own, muted one it is under the 4.5:1 of the audit.
                    dot(state == .idle ? text : color)
                }
            }
            .accessibilityHidden(true)
            // Only the text is the element: one that spanned the dot too would be judged for contrast over the dot.
            Text(state.title)
                .chronoFont(.label)
                .foregroundStyle(text)
        }
        // Combined, so the element is the text's frame (the hidden dot is left out), labelled with the state.
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isStaticText)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.xs)
        .background(color.tintFill, in: Capsule())
        .overlay(Capsule().strokeBorder(color.tintBorder, lineWidth: 1))
        .followsWindowVisibility($isOnScreen)
    }

    private func dot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: Self.dotDiameter, height: Self.dotDiameter)
    }
}

private struct PulsingDot: View {
    let color: Color
    let animation: Animation?
    @State private var isDimmed = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: StatusBadge.dotDiameter, height: StatusBadge.dotDiameter)
            .opacity(isDimmed ? Motion.pulseDotMinimumOpacity : 1)
            .scaleEffect(isDimmed ? Motion.pulseDotMinimumScale : 1)
            .animation(animation, value: isDimmed)
            .onAppear { isDimmed = true }
    }
}

#Preview("StatusBadge") {
    ThemePreviews {
        HStack(spacing: Spacing.md) {
            ForEach(StatusBadge.State.allCases, id: \.self) { StatusBadge(state: $0) }
        }
    }
}
