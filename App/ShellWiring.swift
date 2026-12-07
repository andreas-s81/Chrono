import AppKit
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
        let schedule = dependencies.schedule
        let shortcut = dependencies.menuBar.shortcut
        let loginItem = dependencies.menuBar.loginItem
        let nudges = dependencies.automation.card
        let shell = dependencies.shell
        content.screens[.schedule] = {
            AnyView(
                ScheduleScreen(
                    model: schedule.screen, title: ShellRoute.schedule.screenTitle,
                    breaks: { NudgesCard(model: nudges) }, appearance: { AppearanceCard(model: shell) },
                    shortcuts: { SystemShortcutsCard(model: shortcut, loginItem: loginItem) }))
        }
        content.sidebarFooter = { AnyView(WorkTargetCard(model: schedule.workTarget)) }
        addWorkspaceScreens(to: &content, dependencies)
        content.sheet = PaletteWiring.sheet(for: dependencies.palette)
        let controls = dependencies.tracker.controls
        content.leadingIndicators[.tracker] = { AnyView(RecordingDot(model: controls)) }
        content.quickStartHint = { AnyView(QuickStartHint(model: shortcut, controls: controls)) }
        return content
    }

    /// The Workspace and Preferences screens of the modules built after the tags screen.
    private static func addWorkspaceScreens(to content: inout ShellContent, _ dependencies: AppDependencies) {
        let tracker = dependencies.tracker
        let shell = dependencies.shell
        content.screens[.tracker] = {
            AnyView(TrackerScreen(model: tracker.screen) { shell.select(.portability) })
        }
        let timeline = dependencies.timeline
        content.screens[.timeline] = { AnyView(TimelineScreen(model: timeline)) }
        let analytics = dependencies.analytics
        content.screens[.analytics] = {
            AnyView(AnalyticsScreen(model: analytics, copyToPasteboard: AnalyticsWiring.copyToPasteboard))
        }
        let portability = dependencies.portability
        content.screens[.portability] = {
            AnyView(PortabilityScreen(model: portability.model, reveal: portability.reveal))
        }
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

    /// Registers the modules' handlers for the shell's menu actions (spec app-shell "Action registry"), and makes
    /// any sheet, alert, confirmation dialog or file panel hold the window. Not only the key window's: a sheet
    /// becomes the key window itself, and its own `attachedSheet` is `nil`.
    static func registerActions(shell: RootViewModel, tags: TagsDependencies) {
        shell.addWindowHold { NSApp.windows.contains { $0.attachedSheet != nil } }
        // ⌘T and the sidebar `+`: open the create sheet on the tags screen (spec tags criterion 8). Like every
        // window action, nothing while something holds the window (command-palette D1).
        shell.register(
            ShellActionHandler(isEnabled: true) { [weak shell] in
                shell?.select(.tags)
                tags.screen.presentCreate()
            },
            for: .newTag)
    }
}
