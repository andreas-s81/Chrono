import AppKit
import SwiftUI

/// One of the 10 text styles in spec "Typography". Apply it with `.chronoFont(_:)`.
public struct ChronoTextStyle: Sendable, Hashable {
    public enum Family: String, Sendable, CaseIterable {
        case hankenGrotesk = "HankenGrotesk"
        case jetBrainsMono = "JetBrainsMono"
    }

    /// The four bundled weights. The raw value is the PostScript name's suffix.
    public enum Weight: String, Sendable, CaseIterable {
        case regular = "Regular"
        case medium = "Medium"
        case semibold = "SemiBold"
        case bold = "Bold"

        /// The SwiftUI weight, used for the system-font fallback.
        public var fontWeight: Font.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .semibold: .semibold
            case .bold: .bold
            }
        }
    }

    public let name: String
    public let family: Family
    public let size: CGFloat
    public let weight: Weight
    /// Letter spacing as a fraction of the size (CSS `em`).
    public let trackingEm: CGFloat
    /// Line height as a multiple of the size, or `nil` for the font's own.
    public let lineHeight: CGFloat?
    public let isUppercase: Bool
    public let usesTabularFigures: Bool

    /// The PostScript name of the bundled font file, such as `JetBrainsMono-SemiBold`.
    public var postScriptName: String { "\(family.rawValue)-\(weight.rawValue)" }

    /// Letter spacing in points.
    public var tracking: CGFloat { trackingEm * size }

    /// The bundled font, or SF Pro / SF Mono at the same size and weight when it isn't registered.
    public var font: Font {
        font(usingBundledFonts: NSFont(name: postScriptName, size: size) != nil)
    }

    func font(usingBundledFonts: Bool) -> Font {
        let base: Font =
            if usingBundledFonts {
                .custom(postScriptName, fixedSize: size)
            } else {
                .system(
                    size: size, weight: weight.fontWeight,
                    design: family == .jetBrainsMono ? .monospaced : .default)
            }
        return usesTabularFigures ? base.monospacedDigit() : base
    }

    private init(
        _ name: String, _ family: Family, _ size: CGFloat, _ weight: Weight, trackingEm: CGFloat = 0,
        lineHeight: CGFloat? = nil, isUppercase: Bool = false
    ) {
        self.name = name
        self.family = family
        self.size = size
        self.weight = weight
        self.trackingEm = trackingEm
        self.lineHeight = lineHeight
        self.isUppercase = isUppercase
        self.usesTabularFigures = family == .jetBrainsMono
    }

    /// Main stopwatch.
    public static let hero = ChronoTextStyle("hero", .jetBrainsMono, 72, .semibold)
    /// Menu bar popover stopwatch.
    public static let popoverClock = ChronoTextStyle("popoverClock", .jetBrainsMono, 40, .semibold)
    /// KPI values (`05:24`, `68%`).
    public static let metric = ChronoTextStyle("metric", .jetBrainsMono, 24, .bold)
    /// Card and section titles.
    public static let sectionHeader = ChronoTextStyle(
        "sectionHeader", .hankenGrotesk, 18, .semibold, trackingEm: -0.015)
    /// Rows, inputs.
    public static let body = ChronoTextStyle("body", .hankenGrotesk, 14, .regular, lineHeight: 1.4)
    /// Row titles.
    public static let bodyEmphasis = ChronoTextStyle("bodyEmphasis", .hankenGrotesk, 14, .medium)
    /// Secondary lines.
    public static let caption = ChronoTextStyle("caption", .hankenGrotesk, 12, .regular)
    /// Times (`14:18 – 16:00`) and durations in rows.
    public static let monoCaption = ChronoTextStyle("monoCaption", .jetBrainsMono, 12, .medium)
    /// Keycaps, badges, overline labels ("ELAPSED TIME").
    public static let label = ChronoTextStyle(
        "label", .hankenGrotesk, 11, .semibold, trackingEm: 0.05, isUppercase: true)
    /// Theme badge, dense chips.
    public static let micro = ChronoTextStyle("micro", .hankenGrotesk, 10, .medium)

    /// Every style, in the spec's order, for the gallery.
    public static let allStyles: [ChronoTextStyle] = [
        .hero, .popoverClock, .metric, .sectionHeader, .body, .bodyEmphasis, .caption, .monoCaption, .label, .micro,
    ]
}

extension View {
    /// Applies a Chrono text style: font, tracking, casing and line height.
    public func chronoFont(_ style: ChronoTextStyle) -> some View {
        font(style.font)
            .tracking(style.tracking)
            .textCase(style.isUppercase ? .uppercase : nil)
            .lineHeight(style.lineHeight.map { .multiple(factor: $0) })
    }
}
