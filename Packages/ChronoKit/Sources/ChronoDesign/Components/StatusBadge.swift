import SwiftUI

/// The timer state as a tinted capsule with a dot and uppercase text ("● RECORDING ACTIVE"). The dot
/// pulses while recording, unless Reduce Motion is on.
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
    @SwiftUI.State private var isDimmed = false
    private let state: State

    public init(state: State) {
        self.state = state
    }

    /// What VoiceOver reads.
    public var accessibilityText: String { state.title }

    public var body: some View {
        let color = theme.colors[dynamicMember: state.colorToken]
        let pulses = state.shouldPulse(reduceMotion: reduceMotion)
        HStack(spacing: Spacing.md) {
            Circle()
                .fill(color)
                .frame(width: Self.dotDiameter, height: Self.dotDiameter)
                .opacity(isDimmed ? Motion.pulseDotMinimumOpacity : 1)
                .scaleEffect(isDimmed ? Motion.pulseDotMinimumScale : 1)
                .animation(state.pulseAnimation(reduceMotion: reduceMotion), value: isDimmed)
            Text(state.title)
                .chronoFont(.label)
                .foregroundStyle(color)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.xs)
        .background(color.tintFill, in: Capsule())
        .overlay(Capsule().strokeBorder(color.tintBorder, lineWidth: 1))
        .onAppear { isDimmed = pulses }
        .onChange(of: pulses) { _, newValue in isDimmed = newValue }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isStaticText)
    }
}

#Preview("StatusBadge") {
    ThemePreviews {
        HStack(spacing: Spacing.md) {
            ForEach(StatusBadge.State.allCases, id: \.self) { StatusBadge(state: $0) }
        }
    }
}
