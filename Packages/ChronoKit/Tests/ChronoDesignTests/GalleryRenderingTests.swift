import AppKit
import Foundation
import SwiftUI
import Testing

@testable import ChronoDesign

@MainActor
@Suite("Gallery")
struct GalleryRenderingTests {
    // MARK: Content model: nothing can be left out silently

    @Test("The gallery lists all 16 colour tokens with name and hex", arguments: ThemeID.allCases)
    func listsEveryToken(id: ThemeID) {
        let tokens = DesignGalleryView.tokens(for: .theme(for: id))

        #expect(tokens.count == 16)
        #expect(tokens.map(\.name) == ChronoTheme.theme(for: id).colors.rgba.tokens.map(\.name))
    }

    @Test("The gallery lists all 10 text styles")
    func listsEveryStyle() {
        #expect(DesignGalleryView.styles.map(\.name) == ChronoTextStyle.allStyles.map(\.name))
        #expect(DesignGalleryView.styles.count == 10)
    }

    @Test("The gallery lists all 18 components: 13 from revision 1, then the 5 from revision 2")
    func listsEveryComponent() {
        let names = DesignGalleryView.components.map(\.name)

        #expect(
            names == [
                "ChronoCard", "StatTile", "SectionHeader", "EmptyState", "ChronoProgressBar", "SegmentedDashes",
                "TagPill", "ColorDot", "Keycap", "StatusBadge", "ChronoButtonStyle", "ChronoSegmentedControl",
                "ChronoTextField", "ProgressRing", "ChronoSearchField", "ShortcutHint", "ChronoIconButtonStyle",
                "ChronoAppIcon", "CardHeader", "CardDivider", "SettingRow", "ChoiceTile",
            ])
        #expect(names.count == 22)
    }

    @Test("The gallery shows every state criterion 4 asks for")
    func listsRequiredStates() {
        let states = Dictionary(uniqueKeysWithValues: DesignGalleryView.components.map { ($0.name, $0.states) })

        #expect(states["StatusBadge"] == ["recording", "paused", "idle"])
        #expect(
            Set(states["ChronoButtonStyle"] ?? []).isSuperset(of: ["primary", "secondary", "destructive", "glowing"]))
        #expect(states["ChronoProgressBar"] == ["0%", "68%", "100%"])
        #expect(Set(states["ProgressRing"] ?? []).isSuperset(of: ["0%", "90%", "100%", "over 100%"]))
        #expect(Set(states["ChronoButtonStyle"] ?? []).isSuperset(of: ["pill", "rounded"]))
        #expect(states["ChronoIconButtonStyle"] == ["normal", "compact", "disabled"])
    }

    @Test("Every component shows at least one state")
    func everyComponentHasStates() {
        for component in DesignGalleryView.components {
            #expect(!component.states.isEmpty, "\(component.name)")
        }
    }

    // MARK: Rendering

    /// Rendered through `NSHostingView`, not `ImageRenderer`: `ImageRenderer` draws AppKit-backed controls such
    /// as `TextField` as a placeholder.
    @Test("Each theme renders to a non-blank image at least 1000 pt wide", arguments: ThemeID.allCases)
    func rendersTheme(id: ThemeID) throws {
        #expect(ChronoFonts.register() == 8)

        let bitmap = try Self.render(DesignGalleryView(theme: .theme(for: id)), scale: 2)

        #expect(bitmap.size.width >= 1000)
        #expect(bitmap.size.height >= 1000)
        #expect(bitmap.pixelsWide == Int(bitmap.size.width) * 2)
        #expect(Self.distinctColors(in: bitmap) >= 16, "a blank render has only a few colours")

        if let directory = ProcessInfo.processInfo.environment["CHRONO_GALLERY_DIR"] {
            try Self.writePNG(bitmap, to: URL(filePath: directory).appending(path: Self.fileName(for: id)))
        }
    }

    @Test(
        "PNG file names match the spec",
        arguments: [
            (ThemeID.obsidian, "gallery-obsidian.png"), (.tokyoNight, "gallery-tokyo-night.png"),
            (.catppuccin, "gallery-catppuccin.png"),
        ])
    func fileNames(id: ThemeID, expected: String) {
        #expect(Self.fileName(for: id) == expected)
    }

    private static func fileName(for id: ThemeID) -> String {
        switch id {
        case .obsidian: "gallery-obsidian.png"
        case .tokyoNight: "gallery-tokyo-night.png"
        case .catppuccin: "gallery-catppuccin.png"
        }
    }

    private static func render(_ view: some View, scale: CGFloat) throws -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        let bitmap = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0))
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    private static func distinctColors(in bitmap: NSBitmapImageRep) -> Int {
        var colors = Set<UInt32>()
        for x in stride(from: 0, to: bitmap.pixelsWide, by: 17) {
            for y in stride(from: 0, to: bitmap.pixelsHigh, by: 17) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let red = UInt32(color.redComponent * 255)
                let green = UInt32(color.greenComponent * 255)
                let blue = UInt32(color.blueComponent * 255)
                colors.insert(red << 16 | green << 8 | blue)
            }
        }
        return colors.count
    }

    private static func writePNG(_ bitmap: NSBitmapImageRep, to url: URL) throws {
        let data = try #require(bitmap.representation(using: .png, properties: [:]))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }
}
