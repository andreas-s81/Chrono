import AppIntents
import ChronoCore
import ChronoFeatures
import Foundation

/// A tag a shortcut can start with: not archived, found by name or short code (spec automation D8).
struct TagEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tag"
    static let defaultQuery = TagEntityQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ tag: Tag) {
        id = tag.id
        name = tag.name
    }
}

struct TagEntityQuery: EntityStringQuery {
    @Dependency private var context: IntentContext

    func entities(for identifiers: [TagEntity.ID]) async throws -> [TagEntity] {
        try await tags().filter { identifiers.contains($0.id) }.map(TagEntity.init)
    }

    func entities(matching string: String) async throws -> [TagEntity] {
        try await tags().filter { TagReference(string).matches($0) }.map(TagEntity.init)
    }

    func suggestedEntities() async throws -> [TagEntity] {
        try await tags().map(TagEntity.init)
    }

    private func tags() async throws -> [Tag] {
        do {
            return try await context.commands.startableTags()
        } catch {
            throw IntentFailure(message: AutomationNotifications.reason(error))
        }
    }
}
