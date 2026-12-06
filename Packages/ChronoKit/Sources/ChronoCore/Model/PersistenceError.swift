import Foundation

/// Errors every store reports. GRDB and SQLite errors are translated into these at the store boundary.
public enum PersistenceError: Error, Equatable, Sendable {
    case duplicateTagName(String)
    /// Another tag already uses this short code, ignoring case (spec tags D1).
    case duplicateShortCode(String)
    case notFound
    /// An insert or commit whose id is already stored; nothing is overwritten (spec persistence, revision 3).
    case duplicateID(UUID)
    case invalidEntry(EntryValidationError)
    case invalidTag(TagValidationError)
    case unknownTag(Tag.ID)
    /// A stored setting couldn't be encoded, or read back as the requested type.
    case unreadableSetting(key: String)
    /// A per-day target outside 0–16 h or with a fraction of a second (spec schedule D20).
    case invalidTargetOverride
    /// Holiday data that breaks the format rules (spec schedule D16).
    case invalidHolidayData
    /// Opening or migrating the database failed. The file is left untouched.
    case storageUnavailable(path: String, underlying: String)
}
