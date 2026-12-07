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
    public static let allDay = "timeline.allDay"
    public static func dayOffMark(_ kind: DayOffKind) -> String { "timeline.dayOff.mark.\(kind.rawValue)" }
    public static let dayOffRemove = "timeline.dayOff.remove"
    public static let dayOffConfirm = "timeline.dayOff.confirm"
    /// The ▾ beside Add and its items (D24).
    public static let addMenu = "timeline.add.menu"
    public static let addEntryItem = "timeline.add.entry"
    public static func addDayOff(_ kind: DayOffKind) -> String { "timeline.add.\(kind.rawValue)" }
    /// The day-off sheet (D24) and the Days Off card (D25).
    public static let daysOffKind = "timeline.daysOff.kind"
    public static let daysOffFrom = "timeline.daysOff.from"
    public static let daysOffTo = "timeline.daysOff.to"
    public static let daysOffPreview = "timeline.daysOff.preview"
    public static let daysOffWarning = "timeline.daysOff.warning"
    public static let daysOffMark = "timeline.daysOff.mark"
    public static let daysOffCard = "timeline.daysOff.card"
    public static let daysOffCounts = "timeline.daysOff.counts"
    public static func daysOffRow(_ first: DayKey) -> String { "timeline.daysOff.row.\(first)" }
    public static func daysOffRemove(_ first: DayKey) -> String { "timeline.daysOff.remove.\(first)" }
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
    static let remove = "minus.circle"
    static let more = "chevron.down"
    static let holiday = "flag"
    static let changeUp = "arrow.up.right"
    static let changeDown = "arrow.down.right"
}
