import Foundation

/// A tag (also used as a lightweight project). Identity is the UUID; the name is unique ignoring case.
///
/// Names are stored without `#`. Pills show them as `#name`, the sidebar as `name`.
public struct Tag: Identifiable, Sendable, Equatable, Codable {
    public static let maximumNameLength = 40

    public var id: UUID
    public var name: String
    public var colorHex: String
    public var isDefaultBillable: Bool
    public var sortOrder: Int
    public var isArchived: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        isDefaultBillable: Bool = true,
        sortOrder: Int,
        isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.isDefaultBillable = isDefaultBillable
        self.sortOrder = sortOrder
        self.isArchived = isArchived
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
        return copy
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
}
