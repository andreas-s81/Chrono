import CoreGraphics

/// Where the menu-bar panel goes: centred under its status item and kept on screen.
public enum PanelPlacement {
    /// The panel's bottom-left corner. `anchor` is the item and `screen` the visible frame, both in screen
    /// coordinates, which start at the bottom left.
    public static func origin(under anchor: CGRect, size: CGSize, within screen: CGRect, gap: CGFloat) -> CGPoint {
        let leftmost = screen.minX + gap
        let rightmost = max(leftmost, screen.maxX - size.width - gap)
        let x = min(max(anchor.midX - size.width / 2, leftmost), rightmost)
        let y = max(anchor.minY - gap - size.height, screen.minY)
        return CGPoint(x: x, y: y)
    }

    /// Whether the panel closes when it loses the keyboard. Not when the mouse is on the status item: that click
    /// closes it through the item's toggle, and closing here too would make the same click reopen it.
    public static func closesOnResign(anchor: CGRect?, mouse: CGPoint) -> Bool {
        guard let anchor else { return true }
        return !anchor.contains(mouse)
    }
}
