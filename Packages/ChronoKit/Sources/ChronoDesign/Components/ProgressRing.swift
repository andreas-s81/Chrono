import SwiftUI

/// A circular progress ring, such as the tracker's "Daily Target 90 %" with "6h" in the centre, or the popover's
/// "Today's Focus" (spec revision 2). The main arc is `accentPrimary` and fills to 100%; anything beyond 100% draws
/// as a second arc in `accentSecondary`, so overtime stays visible.
public struct ProgressRing: View {
    /// The ring's size.
    public enum Diameter: Sendable, CaseIterable {
        /// KPI cards.
        case regular
        /// Inline, next to a label.
        case compact

        public var points: CGFloat {
            switch self {
            case .regular: 64
            case .compact: 20
            }
        }

        public var lineWidth: CGFloat {
            switch self {
            case .regular: 6
            case .compact: 3
            }
        }
    }

    /// The arcs start at 12 o'clock.
    private static let startAngle = Angle.degrees(-90)

    @Environment(\.chronoTheme) private var theme
    private let fraction: Double
    private let centerLabel: String?
    private let diameter: Diameter
    /// What VoiceOver calls the ring, such as "Daily target".
    public let label: String

    public init(
        fraction: Double, centerLabel: String? = nil, label: String = DesignStrings.progress,
        diameter: Diameter = .regular
    ) {
        self.fraction = fraction
        self.centerLabel = centerLabel
        self.label = label
        self.diameter = diameter
    }

    /// The fraction, with NaN and negatives as 0.
    private var safeFraction: Double { fraction.isNaN ? 0 : max(fraction, 0) }

    /// The main arc, 0...1.
    public var mainFraction: Double { min(safeFraction, 1) }

    /// The overflow arc beyond 100%, 0...1 (a second lap is not drawn).
    public var overflowFraction: Double { min(max(safeFraction - 1, 0), 1) }

    /// The largest fraction VoiceOver reads; anything beyond (including infinity) reads as this.
    public static let maximumSpokenFraction = 100.0

    /// What VoiceOver reads, such as "90 percent" or "125 percent". Overtime is information, so it isn't clamped
    /// to 100; it is capped at `maximumSpokenFraction` so the conversion to a whole number can't overflow.
    public var accessibilityValueText: String {
        let percentPerFraction = 100.0
        let spoken = min(safeFraction, Self.maximumSpokenFraction)
        return DesignStrings.percent(Int((spoken * percentPerFraction).rounded()))
    }

    public var body: some View {
        let colors = theme.colors
        let stroke = StrokeStyle(lineWidth: diameter.lineWidth, lineCap: .round)
        ZStack {
            Circle().stroke(colors.surfaceHigh, lineWidth: diameter.lineWidth)
            arc(mainFraction, color: colors.accentPrimary, stroke: stroke)
            if overflowFraction > 0 {
                arc(overflowFraction, color: colors.accentSecondary, stroke: stroke)
            }
            if let centerLabel {
                Text(centerLabel)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(colors.textPrimary)
            }
        }
        .frame(width: diameter.points, height: diameter.points)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(accessibilityValueText)
    }

    private func arc(_ amount: Double, color: Color, stroke: StrokeStyle) -> some View {
        Circle()
            .trim(from: 0, to: amount)
            .stroke(color, style: stroke)
            .rotationEffect(Self.startAngle)
    }
}

#Preview("ProgressRing") {
    ThemePreviews {
        HStack(spacing: Spacing.xl) {
            ProgressRing(fraction: 0, centerLabel: "6h")
            ProgressRing(fraction: 0.9, centerLabel: "6h")
            ProgressRing(fraction: 1, centerLabel: "8h")
            ProgressRing(fraction: 1.25, centerLabel: "8h")
            ProgressRing(fraction: 0.68, diameter: .compact)
        }
    }
}
