/// Per-day targets set by hand (spec schedule D20). `schedule` owns the rules; `timeline` owns the UI.
public protocol TargetOverrideStore: Sendable {
    func overrides(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration]
    /// `nil` removes the override. Throws `.invalidTargetOverride`.
    func setOverride(_ target: Duration?, for day: DayKey) async throws
    /// Emits the overrides immediately, then after every change to them.
    func observeOverrides(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: Duration], any Error>
}

/// Shared rules every `TargetOverrideStore` applies.
public enum TargetOverrideRules {
    public static func validate(_ target: Duration) throws(PersistenceError) {
        guard ScheduleLimits.targetOverride.contains(target), target.components.attoseconds == 0 else {
            throw .invalidTargetOverride
        }
    }
}
