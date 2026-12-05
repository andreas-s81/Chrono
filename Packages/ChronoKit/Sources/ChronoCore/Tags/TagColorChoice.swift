import Foundation

/// Which colour a new tag starts with (spec tags D11). The presets come from `ChronoDesign`'s `TagPalette`, so
/// no colour is written here (rule B4).
public enum TagColorChoice {
    /// The first of `presets` that no active tag uses (hex compared ignoring case); the first preset when all are
    /// used; `nil` only without presets.
    public static func defaultColor(from presets: [String], existing: [Tag]) -> String? {
        let used = Set(existing.filter { !$0.isArchived }.map { $0.colorHex.lowercased() })
        return presets.first { !used.contains($0.lowercased()) } ?? presets.first
    }
}
