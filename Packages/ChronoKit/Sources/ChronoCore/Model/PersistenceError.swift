/// Errors every store reports. GRDB and SQLite errors are translated into these at the store boundary.
public enum PersistenceError: Error, Equatable, Sendable {
    case duplicateTagName(String)
    /// Another tag already uses this short code, ignoring case (spec tags D1).
    case duplicateShortCode(String)
    case notFound
    case invalidEntry(EntryValidationError)
    case invalidTag(TagValidationError)
    case unknownTag(Tag.ID)
    /// A stored setting couldn't be encoded, or read back as the requested type.
    case unreadableSetting(key: String)
    /// Opening or migrating the database failed. The file is left untouched.
    case storageUnavailable(path: String, underlying: String)
}
