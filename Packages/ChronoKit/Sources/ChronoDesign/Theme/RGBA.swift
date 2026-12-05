import SwiftUI

/// An sRGB colour with 8-bit channels and an alpha from 0 to 1.
///
/// Tokens are stored as `RGBA` so token and contrast tests do exact maths on the values the UI draws, and
/// they become SwiftUI `Color`s only at the edge (`Color(_:)`).
public struct RGBA: Sendable, Hashable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8
    /// Opacity from 0 (transparent) to 1 (opaque). Values outside that range are clamped.
    public let alpha: Double

    public init(red: UInt8, green: UInt8, blue: UInt8, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = min(max(alpha, 0), 1)
    }

    /// Parses `#RRGGBB` or `#RRGGBBAA` (either case). Anything else, including surrounding whitespace or a
    /// missing `#`, gives `nil`. Use it for user data such as tag colours, never for literals in feature code.
    public init?(hex: String) {
        let digits = hex.dropFirst()
        guard hex.first == "#", digits.count == 6 || digits.count == 8,
            digits.unicodeScalars.allSatisfy(Self.isHexDigit),
            let value = UInt32(digits, radix: 16)
        else { return nil }

        if digits.count == 6 {
            self.init(value)
        } else {
            self.init(value >> 8, alpha: Double(value & 0xff) / 255)
        }
    }

    /// `#rrggbb`, or `#rrggbbaa` when translucent (alpha rounded to the nearest byte). For labels such as the
    /// gallery's swatches and for storing user colours.
    public var hexString: String {
        let bytes = [red, green, blue] + (alpha < 1 ? [UInt8((alpha * Double(UInt8.max)).rounded())] : [])
        return "#" + bytes.map(Self.hexByte).joined()
    }

    /// One byte as two lowercase hex digits, such as `0f`.
    private static func hexByte(_ byte: UInt8) -> String {
        let digits = String(byte, radix: 16)
        return digits.count == 1 ? "0" + digits : digits
    }

    /// `0xRRGGBB`, for the theme tables.
    init(_ rgb: UInt32, alpha: Double = 1) {
        self.init(
            red: UInt8((rgb >> 16) & 0xff),
            green: UInt8((rgb >> 8) & 0xff),
            blue: UInt8(rgb & 0xff),
            alpha: alpha
        )
    }

    private static func isHexDigit(_ scalar: Unicode.Scalar) -> Bool {
        ("0"..."9").contains(scalar) || ("a"..."f").contains(scalar) || ("A"..."F").contains(scalar)
    }
}

extension Color {
    /// The SwiftUI colour for a token value, in sRGB.
    public init(_ rgba: RGBA) {
        self.init(
            .sRGB,
            red: Double(rgba.red) / 255,
            green: Double(rgba.green) / 255,
            blue: Double(rgba.blue) / 255,
            opacity: rgba.alpha
        )
    }

    /// Parses `#RRGGBB` or `#RRGGBBAA`, giving `nil` for anything else. For user data such as tag colours.
    public init?(hex: String) {
        guard let rgba = RGBA(hex: hex) else { return nil }
        self.init(rgba)
    }
}
