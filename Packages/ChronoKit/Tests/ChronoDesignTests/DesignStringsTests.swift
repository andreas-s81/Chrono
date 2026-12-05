import ChronoDesign
import Testing

@Suite("Design strings")
struct DesignStringsTests {
    @Test("Counts and percentages read as English sentences")
    func formatted() {
        #expect(DesignStrings.percent(68) == "68 percent")
        #expect(DesignStrings.count(4, of: 5) == "4 of 5")
        #expect(DesignStrings.entries(1) == "1 entry")
        #expect(DesignStrings.entries(5) == "5 entries")
        #expect(DesignStrings.tag("deepwork") == "Tag deepwork")
    }

    @Test(
        "Every modifier and special key has a spoken name",
        arguments: [
            ("⌃", "Control"), ("⌥", "Option"), ("⇧", "Shift"), ("⌘", "Command"), ("⏎", "Return"), ("↩", "Return"),
            ("⎋", "Escape"), ("⌫", "Delete"), ("⇥", "Tab"), (",", "Comma"), (".", "Period"), ("←", "Left Arrow"),
            ("→", "Right Arrow"), ("↑", "Up Arrow"), ("↓", "Down Arrow"),
        ])
    func keyNames(symbol: String, name: String) {
        #expect(DesignStrings.keyName(symbol) == name)
    }

    @Test("A plain key has no spoken name of its own")
    func plainKey() {
        #expect(DesignStrings.keyName("K") == nil)
    }
}
