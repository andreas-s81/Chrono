import SwiftUI

/// What other modules plug into the shell (spec "Slots"). Built in `App/` and passed to `RootView`. Every field
/// is optional: an empty `ShellContent` is a working shell with placeholder screens. `AnyView` is used only at
/// this boundary, so the shell never refers to another module's types.
@MainActor
public struct ShellContent {
    /// A route's screen, in place of its placeholder.
    public var screens: [ShellRoute: () -> AnyView] = [:]
    /// Sidebar sections between Workspace and System, in this order (`tags` adds "Active Tags").
    public var sidebarSections: [SidebarSection] = []
    /// Pinned to the bottom of the sidebar ("Today's Target").
    public var sidebarFooter: (() -> AnyView)?
    /// Drawn in place of a route's symbol (the recording dot on Live Tracker).
    public var leadingIndicators: [ShellRoute: () -> AnyView] = [:]
    /// Drawn before a route's keycap (the tag count on Projects & Tags; resolved decision 5).
    public var badges: [ShellRoute: () -> AnyView] = [:]

    public init() {}

    /// The sidebar from top to bottom: Workspace, the module sections, System, then the footer.
    public var sidebarLayout: [SidebarItem] {
        func routes(_ section: ShellSection) -> [SidebarItem] {
            [.overline(section)] + section.routes.map(SidebarItem.route)
        }
        return routes(.workspace) + sidebarSections.map { .section($0.id) } + routes(.system)
            + (sidebarFooter == nil ? [] : [.footer])
    }
}

/// A sidebar section from another module, shown under its own overline.
@MainActor
public struct SidebarSection: Identifiable {
    /// Stable and unique, such as `"tags.active"`.
    public let id: String
    /// Shown upper-cased as the overline, such as "Active Tags".
    public let title: String
    public let content: () -> AnyView

    public init(id: String, title: String, content: @escaping () -> AnyView) {
        self.id = id
        self.title = title
        self.content = content
    }
}

/// One entry in `ShellContent.sidebarLayout`.
public enum SidebarItem: Hashable, Sendable {
    case overline(ShellSection)
    case route(ShellRoute)
    /// A module section, by its `SidebarSection.id`.
    case section(String)
    case footer
}
