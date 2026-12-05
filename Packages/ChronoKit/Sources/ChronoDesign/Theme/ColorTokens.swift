import SwiftUI

/// The 16 colour tokens of one theme as exact values (spec "Colour tokens").
public struct ColorValues: Sendable, Equatable {
    /// One token's name and value, for the gallery and the token tests.
    public struct Token: Sendable, Equatable {
        public let name: String
        public let rgba: RGBA
    }

    public let surfaceDim: RGBA
    public let surfaceBase: RGBA
    public let surfaceLow: RGBA
    public let surfaceContainer: RGBA
    public let surfaceHigh: RGBA
    public let accentPrimary: RGBA
    public let accentSecondary: RGBA
    public let accentTertiary: RGBA
    public let textPrimary: RGBA
    public let textSecondary: RGBA
    public let textMuted: RGBA
    public let borderSubtle: RGBA
    public let statusSuccess: RGBA
    public let statusWarning: RGBA
    public let statusDanger: RGBA
    public let onAccent: RGBA

    /// Every token in declaration order. Read by reflection, so a new token can't be left out.
    public var tokens: [Token] {
        Mirror(reflecting: self).children.compactMap { child in
            guard let name = child.label, let rgba = child.value as? RGBA else { return nil }
            return Token(name: name, rgba: rgba)
        }
    }
}

/// A theme's colour tokens as SwiftUI colours: `theme.colors.textPrimary` is a `Color`.
/// The exact values are in `rgba`.
@dynamicMemberLookup
public struct ColorTokens: Sendable, Equatable {
    public let rgba: ColorValues

    public subscript(dynamicMember keyPath: KeyPath<ColorValues, RGBA>) -> Color {
        Color(rgba[keyPath: keyPath])
    }
}

extension Color {
    /// The colour at `Opacity.tintFill`: the fill of tinted badges and pills.
    public var tintFill: Color { opacity(Opacity.tintFill) }

    /// The colour at `Opacity.tintBorder`: the border of tinted badges and pills.
    public var tintBorder: Color { opacity(Opacity.tintBorder) }
}
