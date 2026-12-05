extension Duration {
    private static let secondsPerMinute: Int64 = 60
    private static let minutesPerHour: Int64 = 60

    /// `count` minutes (spec foundation, NFR MN3: time arithmetic uses named units, not `* 60`).
    public static func minutes(_ count: some BinaryInteger) -> Duration {
        .seconds(Int64(count) * secondsPerMinute)
    }

    /// `count` hours.
    public static func hours(_ count: some BinaryInteger) -> Duration {
        .minutes(Int64(count) * minutesPerHour)
    }
}
