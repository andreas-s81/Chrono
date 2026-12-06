/// The fixed units of a clock face, declared once (spec foundation NFR MN2, MN3). They place times on a 24-hour grid
/// and convert between seconds, minutes and hours; elapsed time between dates still goes through `Duration` and the
/// injected `Calendar`, because a real day can be 23 or 25 hours long.
public enum ClockUnits {
    public static let secondsPerMinute = 60
    public static let minutesPerHour = 60
    public static let hoursPerDay = 24
    /// The minutes on a 24-hour grid.
    public static let minutesPerDay = hoursPerDay * minutesPerHour
}
