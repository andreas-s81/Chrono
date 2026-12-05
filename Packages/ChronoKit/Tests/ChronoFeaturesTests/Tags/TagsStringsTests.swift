import ChronoDesign
import Testing

@testable import ChronoFeatures

@Suite("Tags strings")
struct TagsStringsTests {
    @Test("Every preset swatch has its own spoken name, never its hex")
    func colorNames() {
        let names = TagPalette.presets.indices.map(TagsStrings.colorName(at:))
        #expect(Set(names).count == TagPalette.presets.count)
        #expect(names.allSatisfy { !$0.contains("#") })
    }
}
