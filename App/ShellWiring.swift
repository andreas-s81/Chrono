import ChronoFeatures
import SwiftUI

/// Plugs the feature modules into the shell's slots (spec app-shell "Slots"). Composition only: each module
/// brings its own views and view models; this file only connects them.
@MainActor
enum ShellWiring {
    static func content(for dependencies: AppDependencies) -> ShellContent {
        var content = ShellContent()
        let tags = dependencies.tags
        content.screens[.tags] = {
            AnyView(
                TagsScreen(
                    model: tags.screen, title: ShellRoute.tags.screenTitle, createKeycap: ShellAction.newTag.keycap))
        }
        let actions = sidebarActions(shell: dependencies.shell, screen: tags.screen)
        content.projectsList = {
            AnyView(TagsSidebarList(model: tags.sidebar, actions: actions))
        }
        return content
    }

    /// What a sidebar tag row does (spec tags D14).
    private static func sidebarActions(shell: RootViewModel, screen: TagsScreenViewModel) -> TagsSidebarActions {
        TagsSidebarActions(
            select: { id in
                shell.select(.tags)
                screen.focus(id)
            },
            start: { id in Task { await screen.start(id) } },
            edit: { id in
                shell.select(.tags)
                screen.presentEdit(id)
            },
            archive: { id in Task { await screen.setArchived(true, id: id) } })
    }

    /// Registers the modules' handlers for the shell's menu actions (spec app-shell "Action registry").
    static func registerActions(shell: RootViewModel, tags: TagsDependencies) {
        // ⌘T and the sidebar `+`: open the create sheet on the tags screen (spec tags criterion 8).
        shell.register(
            ShellActionHandler(isEnabled: true) { [weak shell] in
                shell?.select(.tags)
                tags.screen.presentCreate()
            },
            for: .newTag)
    }
}
