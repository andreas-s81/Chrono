import ChronoCore
import os

/// The writes behind the tags screen and sidebar: archive, delete, reorder and Start. Each is logged with ids and
/// counts only (NFR QA5).
struct TagsCatalogActions: Sendable {
    let tags: any TagStore
    let timer: TimerService
    let settings: any SettingsStore

    func setArchived(_ isArchived: Bool, tag: Tag) async throws {
        var updated = tag
        updated.isArchived = isArchived
        try await tags.update(updated)
        let verb = isArchived ? "Archived" : "Unarchived"
        logger.notice("\(verb, privacy: .public) tag \(tag.id, privacy: .public)")
    }

    func delete(_ id: Tag.ID, entryCount: Int) async throws {
        try await tags.delete(id: id)
        logger.notice("Deleted tag \(id, privacy: .public) from \(entryCount, privacy: .public) entries")
    }

    func reorder(_ ids: [Tag.ID]) async throws {
        try await tags.reorder(ids)
        logger.notice("Reordered \(ids.count, privacy: .public) tags")
    }

    /// Starts a session on the tag with the default title (schedule D24), switching if one exists (spec tags D8).
    func start(_ id: Tag.ID) async throws {
        let title = await DefaultTitle.resolve("", settings: settings)
        _ = try await timer.start(SessionDraft(title: title, tagIDs: [id]))
    }

    private var logger: Logger { LogCategory.tags.logger }
}
