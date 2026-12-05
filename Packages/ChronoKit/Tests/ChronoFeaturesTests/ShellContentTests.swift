import ChronoFeatures
import SwiftUI
import Testing

/// What other modules plug into the shell (spec "Slots"), as a layout the sidebar draws in order.
@Suite("ShellContent")
@MainActor
struct ShellContentTests {
    @Test("An empty ShellContent lays out the two route sections and nothing else")
    func emptyLayout() {
        #expect(
            ShellContent().sidebarLayout == [
                .overline(.workspace), .route(.tracker), .route(.timeline), .route(.analytics), .route(.tags),
                .overline(.system), .route(.schedule), .route(.portability),
            ])
    }

    @Test("Module sections sit between Workspace and System in registration order, and the footer comes last")
    func filledLayout() {
        var content = ShellContent()
        content.sidebarSections = [
            SidebarSection(id: "tags.active", title: "Active Tags") { AnyView(Text("tags")) },
            SidebarSection(id: "other", title: "Other") { AnyView(Text("other")) },
        ]
        content.sidebarFooter = { AnyView(Text("footer")) }

        #expect(
            content.sidebarLayout == [
                .overline(.workspace), .route(.tracker), .route(.timeline), .route(.analytics), .route(.tags),
                .section("tags.active"), .section("other"),
                .overline(.system), .route(.schedule), .route(.portability),
                .footer,
            ])
    }

    @Test("Slots report what they hold per route")
    func perRouteSlots() {
        var content = ShellContent()
        content.screens[.tracker] = { AnyView(Text("tracker")) }
        content.leadingIndicators[.tracker] = { AnyView(Circle()) }
        content.badges[.tags] = { AnyView(Text("5")) }

        #expect(content.screens[.tracker] != nil)
        #expect(content.screens[.timeline] == nil)
        #expect(content.leadingIndicators[.tracker] != nil)
        #expect(content.badges[.tags] != nil)
        #expect(content.badges[.tracker] == nil)
    }
}
