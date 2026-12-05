import SwiftUI

/// Motion specs (spec "Spacing, radius, elevation, motion"). Resolve them with
/// `animation(_:reduceMotion:)`, passing `@Environment(\.accessibilityReduceMotion)`.
public enum Motion {
    public struct Spec: Sendable, Hashable {
        public enum Curve: Sendable, Hashable {
            case easeInOut
            case easeOut
        }

        public let duration: TimeInterval
        public let curve: Curve
        /// Loops back and forth until the view goes away.
        public let repeatsForever: Bool
    }

    /// The recording button's glow: 2.5 s ease-in-out, looping.
    public static let pulseGlow = Spec(duration: 2.5, curve: .easeInOut, repeatsForever: true)
    /// The recording dot: 1.2 s ease-in-out, looping between full and the minimums below.
    public static let pulseDot = Spec(duration: 1.2, curve: .easeInOut, repeatsForever: true)
    /// Hover and selection: 0.2 s ease-out.
    public static let standard = Spec(duration: 0.2, curve: .easeOut, repeatsForever: false)

    /// The recording dot's opacity at the bottom of its pulse.
    public static let pulseDotMinimumOpacity = Opacity.pulseDotMinimum
    /// The recording dot's scale at the bottom of its pulse.
    public static let pulseDotMinimumScale = 0.85

    /// The animation for `spec`, or `nil` when Reduce Motion is on, so pulses stay static at full opacity
    /// and changes apply at once.
    public static func animation(_ spec: Spec, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        let base: Animation =
            switch spec.curve {
            case .easeInOut: .easeInOut(duration: spec.duration)
            case .easeOut: .easeOut(duration: spec.duration)
            }
        return spec.repeatsForever ? base.repeatForever(autoreverses: true) : base
    }
}
