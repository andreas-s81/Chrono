import ChronoCore

/// One result in the command palette (spec command-palette D3).
public enum PaletteItem: Identifiable, Sendable, Equatable {
    case destination(ShellRoute)
    case tag(Tag)
    case entry(TimeEntry)

    public var id: String {
        switch self {
        case .destination(let route): "route.\(route.rawValue)"
        case .tag(let tag): "tag.\(tag.id.uuidString)"
        case .entry(let entry): "entry.\(entry.id.uuidString)"
        }
    }
}

/// The kinds of result, in the order the palette lists them (spec D5).
public enum PaletteSectionKind: Sendable, Equatable, CaseIterable {
    case destinations, tags, entries
}

/// A titled group of results.
public struct PaletteSection: Identifiable, Sendable, Equatable {
    public let kind: PaletteSectionKind
    public let items: [PaletteItem]

    public var id: PaletteSectionKind { kind }
}
