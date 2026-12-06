import ChronoFeatures
import SwiftUI
import Testing

/// What other modules plug into the shell (spec "Slots", revision 2), as a layout the sidebar draws in order.
@Suite("ShellContent")
@MainActor
struct ShellContentTests {
    @Test("An empty ShellContent lays out the header, the three groups and nothing else")
    func emptyLayout() {
        #expect(
            ShellContent().sidebarLayout == [
                .header,
                .overline(.workspace), .route(.tracker), .route(.timeline), .route(.analytics),
                .projectsHeader,
                .overline(.preferences), .route(.schedule), .route(.appearance), .route(.portability),
            ])
    }

    @Test("The projects list sits under the PROJECTS & TAGS header, and the footer comes last")
    func filledLayout() {
        var content = ShellContent()
        content.projectsList = { AnyView(Text("tags")) }
        content.sidebarFooter = { AnyView(Text("footer")) }

        let layout = content.sidebarLayout

        #expect(
            layout == [
                .header,
                .overline(.workspace), .route(.tracker), .route(.timeline), .route(.analytics),
                .projectsHeader, .projectsList,
                .overline(.preferences), .route(.schedule), .route(.appearance), .route(.portability),
                .footer,
            ])
        #expect(layout.last == .footer)
        #expect(layout.filter { $0 == .projectsList }.count == 1)
    }

    @Test("Slots report what they hold per route")
    func perRouteSlots() {
        var content = ShellContent()
        content.screens[.tracker] = { AnyView(Text("tracker")) }
        content.leadingIndicators[.tracker] = { AnyView(Circle()) }
        content.quickStartHint = { AnyView(Text("⌥Space")) }

        #expect(content.screens[.tracker] != nil)
        #expect(content.screens[.timeline] == nil)
        #expect(content.leadingIndicators[.tracker] != nil)
        #expect(content.quickStartHint != nil)
        #expect(ShellContent().quickStartHint == nil)
        #expect(ShellContent().sheet == nil)
    }
}
