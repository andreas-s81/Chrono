/// The timeline's named numbers (spec timeline, NFR MN2).
public enum TimelineLimits {
    /// Minutes per grid slot, and the snap for dragging (D4).
    public static let zoomSteps = [15, 30, 60]
    public static let defaultZoomStep = 60
    /// How much − and + move a day's target (D16).
    public static let targetStep = Duration.minutes(15)
    /// Tags shown as dots on a month day (D19).
    public static let monthTagDots = 3
    /// The quick presets' lengths, in the design's order: Review, Audit, Sync, Docs (D17).
    public static let presetLengths: [Duration] = [.minutes(45), .minutes(75), .minutes(30), .minutes(60)]
}
