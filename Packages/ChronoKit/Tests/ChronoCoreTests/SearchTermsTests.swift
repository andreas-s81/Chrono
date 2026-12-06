import Testing

@testable import ChronoCore

@Suite("SearchTerms")
struct SearchTermsTests {
    private func matches(_ query: String, _ fields: [String]) -> Bool {
        SearchTerms(query).matches(folded: fields.map(SearchTerms.fold))
    }

    @Test("An empty or blank query is empty and matches everything")
    func empty() {
        #expect(SearchTerms("").isEmpty)
        #expect(SearchTerms("  \t\n ").isEmpty)
        #expect(matches("", ["anything"]))
        #expect(matches("   ", []))
    }

    @Test("One word is found inside a field")
    func oneTerm() {
        #expect(matches("deep", ["Deep work"]))
        #expect(matches("ork", ["Deep work"]))
        #expect(!matches("play", ["Deep work"]))
    }

    @Test("Every word must be found, in any field and in any order")
    func allTerms() {
        #expect(matches("work deep", ["Deep work"]))
        #expect(matches("deep alpha", ["Deep work", "Project Alpha"]))
        #expect(!matches("deep beta", ["Deep work", "Project Alpha"]))
    }

    @Test("Case and accents don't matter")
    func folding() {
        #expect(matches("CAFE", ["Planning at the café"]))
        #expect(matches("café", ["CAFE"]))
        #expect(matches("ÜBER", ["über"]))
    }

    @Test("Extra whitespace between words is ignored")
    func whitespace() {
        #expect(SearchTerms("  deep \n  work ").terms == ["deep", "work"])
    }

    @Test("A non-empty query matches nothing when there are no fields")
    func noFields() {
        #expect(!matches("x", []))
    }
}
