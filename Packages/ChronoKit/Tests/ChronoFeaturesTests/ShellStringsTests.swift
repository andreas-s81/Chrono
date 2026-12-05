import Foundation
import Testing

@testable import ChronoFeatures

/// The shell's String Catalog (NFR MN5): every string reads back in English, and the catalog and
/// `ShellStrings.swift` list the same keys, so none is missing or stale.
@Suite("Shell strings")
struct ShellStringsTests {
    private static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/ChronoFeatures")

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

    @Test("The catalog has one entry per localized string in ShellStrings, and every key is used there")
    func catalogMatchesSource() throws {
        let source = try String(contentsOf: Self.sources.appending(path: "Shell/ShellStrings.swift"), encoding: .utf8)
        let data = try Data(contentsOf: Self.sources.appending(path: "Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let keys = try #require(catalog["strings"] as? [String: Any]).keys

        let lookups = source.matches(of: /String\(\s*localized:/).count
        #expect(keys.count == lookups)
        for key in keys {
            let firstWords = key.split(separator: "%").first.map(String.init) ?? key
            #expect(source.contains(firstWords), "stale catalog key: \(key)")
        }
    }
}
