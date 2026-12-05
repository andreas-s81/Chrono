import AppKit
import ChronoDesign
import CryptoKit
import Foundation
import Testing

@Suite("Bundled fonts")
struct FontTests {
    private static let expectedPostScriptNames = [
        "HankenGrotesk-Regular", "HankenGrotesk-Medium", "HankenGrotesk-SemiBold", "HankenGrotesk-Bold",
        "JetBrainsMono-Regular", "JetBrainsMono-Medium", "JetBrainsMono-SemiBold", "JetBrainsMono-Bold",
    ]

    /// The checked-in font folder, read from the source tree so the test proves what is committed.
    private static let fontsDirectory = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .appending(path: "../../Sources/ChronoDesign/Resources/Fonts")
        .standardizedFileURL

    @Test("ChronoFonts lists the 8 bundled PostScript names")
    func listsEightPostScriptNames() {
        #expect(ChronoFonts.postScriptNames == Self.expectedPostScriptNames)
    }

    @Test("After register(), all 8 PostScript names resolve through NSFont")
    func registeredFontsResolve() {
        let available = ChronoFonts.register()

        #expect(available == 8)
        for name in Self.expectedPostScriptNames {
            #expect(NSFont(name: name, size: 12) != nil, "\(name)")
        }
    }

    @Test("Calling register() twice is harmless")
    func registerTwice() {
        let first = ChronoFonts.register()
        let second = ChronoFonts.register()

        #expect(first == 8)
        #expect(second == 8)
    }

    @Test("Each family's OFL.txt ships next to its fonts", arguments: ["HankenGrotesk", "JetBrainsMono"])
    func licenceIsPresent(family: String) throws {
        let licence = Self.fontsDirectory.appending(path: "\(family)/OFL.txt")
        let text = try String(contentsOf: licence, encoding: .utf8)

        #expect(text.contains("SIL Open Font License, Version 1.1"))
    }

    @Test("The font folder holds exactly the upstream file names")
    func folderHoldsUpstreamNames() throws {
        let enumerator = try #require(FileManager.default.enumerator(atPath: Self.fontsDirectory.path()))
        let files = (enumerator.allObjects as? [String] ?? []).filter { !$0.hasSuffix("/") && $0.contains(".") }

        let expected =
            Self.expectedPostScriptNames.map { name in
                "\(name.split(separator: "-")[0])/\(name).ttf"
            } + ["HankenGrotesk/OFL.txt", "JetBrainsMono/OFL.txt", "SOURCES.md"]
        #expect(files.sorted() == expected.sorted())
    }

    @Test("Every SHA-256 in SOURCES.md matches its file")
    func sourcesHashesMatch() throws {
        let sources = try String(contentsOf: Self.fontsDirectory.appending(path: "SOURCES.md"), encoding: .utf8)
        let rows = sources.matches(of: /\| `([^`]+)` \|[^|]+\| `([0-9a-f]{64})` \|/)

        #expect(rows.count == 10)
        for row in rows {
            let path = String(row.output.1)
            let data = try Data(contentsOf: Self.fontsDirectory.appending(path: path))
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            #expect(digest == String(row.output.2), "\(path)")
        }
    }
}
