import Foundation

/// The palette's words that a view model produces (NFR MN5). The sheet's own words are in `PaletteViewStrings`.
enum PaletteStrings {
    static func loadFailed(_ reason: String) -> String {
        String(localized: "Couldn't search your entries and tags: \(reason)", bundle: .module)
    }
}
