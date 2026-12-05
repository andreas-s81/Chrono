import Foundation

/// A tag (also used as a lightweight project). Identity is the UUID; the name is unique ignoring case.
///
/// Names are stored without `#`. Pills show them as `#name`, the sidebar as `name`.
public struct Tag: Identifiable, Sendable, Equatable, Codable {
    public static let maximumNameLength = 40
    /// The description shown on the tag's card (spec tags D2).
    public static let maximumSummaryLength = 200
    /// The free-text type, such as Personal, Ops or Health (spec tags D2).
    public static let maximumKindLength = 24

    public var id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var isArchived: Bool
    /// 2–4 characters, `A`–`Z` or `0`–`9`, starting with a letter; stored uppercase (spec tags D1).
    public var shortCode: String?
    /// One line describing the tag; "Description" in the UI.
    public var summary: String?
    /// A free-text type; "Type" in the UI.
    public var kind: String?
    /// How much time the tag should get per week, if anything (spec tags D3).
    public var weeklyTarget: Duration?

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        sortOrder: Int,
        isArchived: Bool = false,
        shortCode: String? = nil,
        summary: String? = nil,
        kind: String? = nil,
        weeklyTarget: Duration? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.shortCode = shortCode
        self.summary = summary
        self.kind = kind
        self.weeklyTarget = weeklyTarget
    }

    /// Returns a normalized copy (trimmed, NFC-composed name) or throws the first rule broken.
    public func validated() throws(TagValidationError) -> Tag {
        var copy = self
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        guard !name.isEmpty else { throw .emptyName }
        guard name.count <= Self.maximumNameLength else { throw .nameTooLong(maximum: Self.maximumNameLength) }
        guard name.unicodeScalars.allSatisfy(Self.allowedNameScalars.contains) else {
            throw .invalidNameCharacters
        }
        guard colorHex.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil else { throw .invalidColor }
        copy.name = name
        copy.shortCode = try ShortCode.normalized(shortCode)
        copy.summary = try Self.trimmed(
            summary, maximum: Self.maximumSummaryLength, error: { .summaryTooLong(maximum: $0) })
        copy.kind = try Self.trimmed(kind, maximum: Self.maximumKindLength, error: { .kindTooLong(maximum: $0) })
        if let weeklyTarget, !TagTarget.isValid(weeklyTarget) { throw .weeklyTargetOutOfRange }
        return copy
    }

    /// `text` trimmed, `nil` when empty, or `error(maximum)` when longer than `maximum` characters.
    private static func trimmed(
        _ text: String?, maximum: Int, error: (Int) -> TagValidationError
    ) throws(TagValidationError) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        guard text.count <= maximum else { throw error(maximum) }
        return text
    }

    /// Unicode letters, decimal digits, `-` and `_`. No whitespace and no `#`.
    private static let allowedNameScalars = CharacterSet.letters
        .union(.decimalDigits)
        .union(CharacterSet(charactersIn: "-_"))
}

public enum TagValidationError: Error, Equatable, Sendable {
    case emptyName
    case nameTooLong(maximum: Int)
    case invalidNameCharacters
    case invalidColor
    /// Not 2–4 characters of `A`–`Z` and `0`–`9` starting with a letter (spec tags D1).
    case invalidShortCode
    case summaryTooLong(maximum: Int)
    case kindTooLong(maximum: Int)
    /// Outside 0.5–100 h or not a multiple of 0.5 h (spec tags D3).
    case weeklyTargetOutOfRange
}
