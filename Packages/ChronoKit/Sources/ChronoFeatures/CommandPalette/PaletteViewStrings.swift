import Foundation

/// The words in the command palette sheet (NFR MN5). What the view model says is in `PaletteStrings`.
enum PaletteViewStrings {
    static var search: String { String(localized: "Search", bundle: .module) }
    static var prompt: String { String(localized: "Search screens, tags and entries…", bundle: .module) }
    static var goTo: String { String(localized: "Go To", bundle: .module) }
    static var entries: String { String(localized: "Entries", bundle: .module) }
    static var archived: String { String(localized: "Archived", bundle: .module) }
    static func noMatches(_ query: String) -> String {
        String(localized: "No matches for “\(query)”", bundle: .module)
    }

    /// What VoiceOver reads for each kind of row: the name, then what it is.
    static func screenLabel(_ title: String) -> String { String(localized: "\(title), screen", bundle: .module) }
    static func tagLabel(_ name: String) -> String { String(localized: "\(name), tag", bundle: .module) }
    static func archivedTagLabel(_ name: String) -> String {
        String(localized: "\(name), archived tag", bundle: .module)
    }
    static func entryLabel(_ title: String, duration: String, date: String) -> String {
        String(localized: "\(title), entry, \(duration), \(date)", bundle: .module)
    }
}
