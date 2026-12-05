import SwiftUI

/// A thin capsule bar: `accentPrimary` fill on a `surfaceHigh` track. The fraction is clamped to 0...1.
public struct ChronoProgressBar: View {
    @Environment(\.chronoTheme) private var theme
    private let fraction: Double
    /// What VoiceOver calls the bar, such as "Daily target".
    public let label: String

    public init(fraction: Double, label: String = DesignStrings.progress) {
        self.fraction = fraction
        self.label = label
    }

    /// The fraction within 0...1. NaN counts as 0.
    public var clampedFraction: Double {
        fraction.isNaN ? 0 : min(max(fraction, 0), 1)
    }

    /// The value VoiceOver reads, such as "68 percent".
    public var accessibilityValueText: String {
        DesignStrings.percent(Int((clampedFraction * 100).rounded()))
    }

    public var body: some View {
        Capsule()
            .fill(theme.colors.surfaceHigh)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(theme.colors.accentPrimary)
                        .frame(width: proxy.size.width * clampedFraction)
                }
            }
            .frame(height: Spacing.sm)
            .progressAccessibility(label, value: accessibilityValueText, fraction: clampedFraction)
    }
}

extension View {
    /// Presents a drawn gauge to VoiceOver as a progress indicator, so it has a role as well as a name and value.
    func progressAccessibility(_ label: String, value: String, fraction: Double) -> some View {
        accessibilityRepresentation {
            ProgressView(value: fraction) { Text(label) }
                .accessibilityLabel(label)
                .accessibilityValue(value)
        }
    }
}

/// A row of short capsules, `filled` of `total` in `accentPrimary` ("4 of 5 focus sessions").
public struct SegmentedDashes: View {
    /// The width of one dash.
    public static let dashWidth: CGFloat = 20

    @Environment(\.chronoTheme) private var theme
    private let filled: Int
    private let total: Int
    /// What VoiceOver calls the row, such as "Focus sessions".
    public let label: String

    /// Counts below zero become zero, and `filled` is clamped to `total`.
    public init(filled: Int, total: Int, label: String = DesignStrings.progress) {
        self.total = max(total, 0)
        self.filled = min(max(filled, 0), self.total)
        self.label = label
    }

    /// One entry per segment: `true` when filled.
    public var segments: [Bool] {
        (0..<total).map { $0 < filled }
    }

    /// The value VoiceOver reads, such as "4 of 5".
    public var accessibilityValueText: String { DesignStrings.count(filled, of: total) }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, isFilled in
                Capsule()
                    .fill(isFilled ? theme.colors.accentPrimary : theme.colors.surfaceHigh)
                    .frame(width: Self.dashWidth, height: Spacing.sm)
            }
        }
        .progressAccessibility(label, value: accessibilityValueText, fraction: Double(filled) / Double(max(total, 1)))
    }
}

#Preview("Progress") {
    ThemePreviews {
        ChronoProgressBar(fraction: 0)
        ChronoProgressBar(fraction: 0.68)
        ChronoProgressBar(fraction: 1)
        SegmentedDashes(filled: 4, total: 5)
    }
    .frame(width: 600)
}
