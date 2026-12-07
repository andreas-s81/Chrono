import XCTest

extension XCUIApplication {
    /// Apple's accessibility audit (NFR QA6), with a few narrow exemptions for things no view of Chrono's can
    /// change. Every other finding fails the test.
    ///
    /// 1. An unnamed group (or other container) that is only a wrapper: empty, or holding exactly one element that does have a name.
    ///    AppKit puts these around the window, each split view column, the toolbar and a sheet, and labelling the
    ///    SwiftUI views inside does not reach them.
    /// 2. "Action is missing" on a menu button or a pop-up button: a macOS menu offers "show menu", not "press".
    /// 3. A parent/child finding that names no element: there is nothing to act on.
    /// 4. With a sheet up, contrast: macOS dims the window behind it, and the audit measures the dimmed pixels.
    ///    Contrast is audited on the same views without the sheet.
    /// 5. Contrast on an element cut off by the window's edge, or scrolled wholly or partly out of a scroll view's
    ///    visible area, such as a row under the tracker's shortcut bar: the audit measures the pixels drawn there
    ///    instead.
    /// 6. On the hosted CI runner (`CHRONO_SKIP_CONTRAST_AUDIT` is set, passed as `TEST_RUNNER_CHRONO_SKIP_CONTRAST_AUDIT`),
    ///    no contrast audit: the runner is a virtual machine with a small non-Retina display, and the audit flagged one
    ///    legible label per screen that passes on a Mac. The colour tokens are checked for WCAG AA in the design-system
    ///    tests, and the full audit still runs locally.
    @MainActor
    func auditAccessibility(behindSheet: Bool = false) throws {
        let skipsContrast = behindSheet || ProcessInfo.processInfo.environment["CHRONO_SKIP_CONTRAST_AUDIT"] != nil
        let types: XCUIAccessibilityAuditType = skipsContrast ? .all.subtracting(.contrast) : .all
        let window = windows.matching(identifier: "main").firstMatch.frame
        let scrollViews = scrollViews.allElementsBoundByIndex.map(\.frame).filter { !$0.isEmpty }
        // Partly outside the window, or in a scroll view's column but not wholly in what it shows: scrolled out of
        // sight, whole or in part, such as a row under the tracker's shortcut bar.
        func isCutOff(_ frame: CGRect) -> Bool {
            let sticksOut = !window.isEmpty && window.intersects(frame) && !window.contains(frame)
            let scrolledAway = scrollViews.contains { view in
                view.minX <= frame.minX && frame.maxX <= view.maxX && !view.contains(frame)
            }
            return sticksOut || scrolledAway
        }
        try performAccessibilityAudit(for: types) { issue in
            guard let element = issue.element else { return issue.auditType == .parentChild }
            if issue.auditType == .contrast, isCutOff(element.frame) { return true }
            if issue.auditType == .action {
                return element.elementType == .menuButton || element.elementType == .popUpButton
            }
            guard issue.auditType == .sufficientElementDescription, [.group, .other].contains(element.elementType),
                element.identifier.isEmpty
            else { return false }
            return element.isOnlyAWrapper
        }
    }
}

extension XCUIElement {
    /// Whether the element holds nothing, or one child that has a name of its own.
    @MainActor
    fileprivate var isOnlyAWrapper: Bool {
        let children = children(matching: .any)
        guard children.count > 0 else { return true }
        let child = children.firstMatch
        return children.count == 1 && !(child.identifier.isEmpty && child.label.isEmpty)
    }
}
