/// What the user types before or while a timer runs: the parts of a session they choose. Validated like an entry
/// when saved (title ≤ 500 characters, tags unique).
public struct SessionDraft: Sendable, Equatable {
    public var title: String
    public var tagIDs: [Tag.ID]
    public var notes: String?

    public init(title: String = "", tagIDs: [Tag.ID] = [], notes: String? = nil) {
        self.title = title
        self.tagIDs = tagIDs
        self.notes = notes
    }
}
