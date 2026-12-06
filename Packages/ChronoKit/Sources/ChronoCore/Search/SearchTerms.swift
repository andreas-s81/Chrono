import Foundation

/// What someone typed into a search field (spec command-palette D4): words separated by whitespace, all of which
/// must be found. Case and diacritics don't matter. Text is folded once with `fold`, so a keystroke only folds the
/// query and the candidates are compared with a plain `contains`.
public struct SearchTerms: Sendable, Equatable {
    public let terms: [String]

    public init(_ query: String) {
        terms = Self.fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// No words typed: everything matches.
    public var isEmpty: Bool { terms.isEmpty }

    /// Lower-cased and without accents, so "Café" and "cafe" are the same text.
    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// Whether every word is inside at least one of `fields`, which must already be folded.
    public func matches(folded fields: [String]) -> Bool {
        terms.allSatisfy { term in fields.contains { $0.contains(term) } }
    }
}
