import SwiftUI

/// What other modules plug into the shell (spec "Slots"). Built in `App/` and passed to `RootView`. Every field
/// is optional: an empty `ShellContent` is a working shell with placeholder screens. `AnyView` is used only at
/// this boundary (NFR AR8), so the shell never refers to another module's types.
@MainActor
public struct ShellContent {
    /// A route's screen, in place of its placeholder.
    public var screens: [ShellRoute: () -> AnyView] = [:]
    /// The tag list under the PROJECTS & TAGS header (`tags`).
    public var projectsList: (() -> AnyView)?
    /// Pinned to the bottom of the sidebar: the "Focus Target" card (`schedule`).
    public var sidebarFooter: (() -> AnyView)?
    /// Drawn in place of a route's symbol (the recording dot on Timer, from `tracker`).
    public var leadingIndicators: [ShellRoute: () -> AnyView] = [:]
    /// The toolbar's ⌥Space quick-start hint (`menu-bar`).
    public var quickStartHint: (() -> AnyView)?

    public init() {}

    /// The sidebar from top to bottom. `SidebarView` draws exactly this list.
    public var sidebarLayout: [SidebarItem] {
        let workspace = SidebarGroup.workspace.routes.map(SidebarItem.route)
        let preferences = SidebarGroup.preferences.routes.map(SidebarItem.route)
        return [.header, .overline(.workspace)] + workspace
            + [.projectsHeader] + (projectsList == nil ? [] : [.projectsList])
            + [.overline(.preferences)] + preferences
            + (sidebarFooter == nil ? [] : [.footer])
    }
}

/// One entry in `ShellContent.sidebarLayout`.
public enum SidebarItem: Hashable, Sendable {
    /// The app icon and name.
    case header
    case overline(SidebarGroup)
    case route(ShellRoute)
    /// The PROJECTS & TAGS header: selects `.tags`, with a `+` for `ShellAction.newTag`.
    case projectsHeader
    /// The `projectsList` slot.
    case projectsList
    /// The `sidebarFooter` slot, pinned to the bottom.
    case footer
}
