import Foundation

/// The rule for a tag's optional short code, such as `WRT` (spec tags D1).
public enum ShortCode {
    /// How many characters a short code has.
    public static let lengthRange = 2...4

    /// The code trimmed and uppercased, `nil` when empty, or `.invalidShortCode`.
    ///
    /// The pattern is ASCII on purpose: codes are typed as quick labels, and `Ä` or `ß` would uppercase
    /// differently from how SQLite's `NOCASE` compares them.
    public static func normalized(_ code: String?) throws(TagValidationError) -> String? {
        guard let code = code?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty else { return nil }
        let upper = code.uppercased()
        guard lengthRange.contains(upper.count), upper.wholeMatch(of: /[A-Z][A-Z0-9]*/) != nil else {
            throw .invalidShortCode
        }
        return upper
    }
}
