/// The tracker's named numbers (spec tracker, NFR MN2).
public enum TrackerLimits {
    /// The Afternoon block starts at noon, the Evening block at 18:00 (D10).
    public static let afternoonStartHour = 12
    public static let eveningStartHour = 18
    /// Session dashes shown (D3).
    public static let minimumDashes = 4
    public static let maximumDashes = 12
    /// Tag chips in the hero (D6).
    public static let maximumTagChips = 5
    /// A new manual entry's length, the step its times are rounded to, and the shortest default (D15).
    public static let manualEntryMinutes = 30
    public static let manualEntryStepMinutes = 5
    /// What the hero's "Started" menu moves the start by, earlier and later, in minutes (spec session-start-edit D5).
    public static let startEarlierMinutes = [5, 10, 15, 30]
    public static let startLaterMinutes = [5]
}
