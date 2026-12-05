import Foundation
import Testing

@testable import ChronoFeatures

/// The feature String Catalog (NFR MN5): every string reads back in English, and the catalog and the modules'
/// `*Strings.swift` files list the same keys, so none is missing or stale.
@Suite("Shell strings")
struct ShellStringsTests {
    private static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/ChronoFeatures")

    /// How much of a key's literal text must appear in the source.
    private static let literalPrefixLength = 20

    @Test("Alert and startup text reads back in English")
    func alertText() {
        #expect(ShellStrings.themeSaveFailedTitle == "Chrono couldn't save the theme")
        #expect(ShellStrings.themeSaveFailedMessage("Disk full.") == "The theme applies until you quit. Disk full.")
        #expect(ShellStrings.ok == "OK")
        #expect(ShellStrings.startupHeadline == "Chrono can't open its database")
        #expect(ShellStrings.startupExplanation("/x.sqlite").hasPrefix("The file at /x.sqlite couldn't be opened."))
        #expect(ShellStrings.today("Oct 24") == "Today, Oct 24")
    }

    @Test("Menu text keeps its ellipsis where the item asks for more input")
    func menuText() {
        #expect(ShellStrings.settingsMenu == "Settings…")
        #expect(ShellStrings.newTagMenu == "New Tag…")
        #expect(ShellStrings.newTag == "New Tag")
        #expect(ShellStrings.searchPrompt == "Quick search or command…")
    }

    @Test("The catalog has one entry per localized string in the modules' *Strings.swift files, and every key is used")
    func catalogMatchesSource() throws {
        let source = try Self.stringsSources().joined(separator: "\n")
        let data = try Data(contentsOf: Self.sources.appending(path: "Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let keys = try #require(catalog["strings"] as? [String: Any]).keys

        let lookups = source.matches(of: /String\(\s*localized:/).count
        #expect(keys.count == lookups)
        for key in keys {
            // The start of the longest literal run between placeholders, which the interpolated source spells out
            // too. Only its start: long keys are wrapped with `\` line continuations in the source.
            let runs = key.split(separator: /%(?:@|l{0,2}d)/).map(String.init)
            let longest = runs.max { $0.count < $1.count } ?? key
            let literal = String(longest.prefix(Self.literalPrefixLength))
            #expect(source.contains(literal), "stale catalog key: \(key)")
        }
    }

    /// Every module's strings table (`ShellStrings.swift`, `TagsStrings.swift`, …), which hold all the lookups.
    private static func stringsSources() throws -> [String] {
        let files =
            FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.lastPathComponent.hasSuffix("Strings.swift") } ?? []
        return try files.map { try String(contentsOf: $0, encoding: .utf8) }
    }
}
