import ChronoCore

/// The timeline's `UserDefaults` keys (NFR MN4).
enum TimelineDefaultsKey {
    static let zoom = "timeline.zoom"
}

/// Accessibility identifiers of the timeline (NFR MN4), for UI tests.
public enum TimelineAccessibilityID {
    public static let previous = "timeline.previous"
    public static let next = "timeline.next"
    public static let today = "timeline.today"
    public static let addEntry = "timeline.add"
    public static let scope = "timeline.scope"
    public static let block = "timeline.block"
    public static let monthDay = "timeline.monthDay"
    public static let inspectorEdit = "timeline.inspector.edit"
    public static let inspectorDuplicate = "timeline.inspector.duplicate"
    public static let inspectorDelete = "timeline.inspector.delete"
    public static let legendTag = "timeline.legend.tag"
    public static let inspectorDiscard = "timeline.inspector.discard"
    public static let inspector = "timeline.inspector"
    public static let logWorkday = "timeline.workday.log"
    public static let workdayReason = "timeline.workday.reason"
    public static let dayOffMenu = "timeline.dayOff.menu"
    public static func dayOffMark(_ kind: DayOffKind) -> String { "timeline.dayOff.mark.\(kind.rawValue)" }
    public static let dayOffRemove = "timeline.dayOff.remove"
    public static let dayOffConfirm = "timeline.dayOff.confirm"
}

/// The timeline's SF Symbols (NFR MN4).
enum TimelineSymbol {
    static let previous = "chevron.left"
    static let next = "chevron.right"
    static let add = "plus"
    static let overlap = "exclamationmark.triangle.fill"
    static let lower = "minus"
    static let raise = "plus"
    static let reset = "arrow.uturn.backward"
    static let reached = "checkmark.circle.fill"
    static let duplicate = "plus.square.on.square"
    static let edit = "pencil"
    static let delete = "trash"
    static let changeUp = "arrow.up.right"
    static let changeDown = "arrow.down.right"
}
