/// Grid or table on the Projects & Tags screen (spec tags D12).
public enum TagsViewMode: String, CaseIterable, Sendable {
    case grid
    case table
}

/// `UserDefaults` keys of the tags module (NFR MN4).
enum TagsDefaultsKey {
    static let viewMode = "tags.viewMode"
}
