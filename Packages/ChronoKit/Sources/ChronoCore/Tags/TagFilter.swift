import Foundation

/// The "Filter tags…" rule (spec tags D13).
public enum TagFilter {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Whether `tag`'s name, short code, type or description contains `query`, ignoring case and diacritics. A blank
    /// query matches every tag.
    public static func matches(_ tag: Tag, query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let fields = [tag.name, tag.shortCode, tag.kind, tag.summary].compactMap(\.self)
        return fields.contains { $0.range(of: query, options: options) != nil }
    }
}
