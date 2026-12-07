import ChronoCore
import Foundation
import Observation

/// The Lunch Deduction dialog (spec schedule D33): a copy of the stored lunch rule, stored with Apply. Its chips are
/// the presets, plus the stored value when it is none of them.
@MainActor
@Observable
public final class LunchEditor: Identifiable {
    /// The copy.
    public var rule: LunchRule
    /// A failed Apply; the dialog stays open with the copy.
    public private(set) var failure: String?
    public private(set) var isApplying = false
    private let stored: LunchRule
    private let screen: ScheduleScreenViewModel

    init(screen: ScheduleScreenViewModel) {
        self.screen = screen
        stored = screen.settings.automation.lunch
        rule = stored
    }

    var calendar: Calendar { screen.calendar }

    /// The threshold chips: the presets and an off-preset stored value, in order.
    public var thresholds: [Duration] { Self.choices(ScheduleLimits.lunchThresholdPresets, adding: stored.threshold) }

    /// The duration chips: the presets and an off-preset stored value, in order.
    public var deductions: [Duration] { Self.choices(ScheduleLimits.lunchDeductionPresets, adding: stored.deduction) }

    /// The first rule the stored value with this rule breaks: the lunch start must lie in the core window (D9).
    public var issue: ScheduleValidationError? {
        var settings = screen.settings
        settings.automation.lunch = rule
        do {
            _ = try settings.validated()
            return nil
        } catch {
            return error
        }
    }

    public var canApply: Bool { issue == nil && !isApplying }

    /// Under the rows: what the chosen mode does, or why Apply is off.
    public func info(locale: Locale) -> String {
        if let issue { return ScheduleStrings.issue(issue, calendar: calendar) }
        let length = ScheduleStrings.compact(rule.deduction, locale: locale)
        return ScheduleStrings.lunchInfo(rule.mode, length: length)
    }

    /// Stores the rule over the latest stored value; `false` when it failed and the dialog stays.
    public func apply() async -> Bool {
        guard canApply else { return false }
        isApplying = true
        defer { isApplying = false }
        let lunch = rule
        do {
            try await screen.write { $0.automation.lunch = lunch }
            return true
        } catch {
            failure = ScheduleStrings.dialogFailed(ErrorStrings.reason(error))
            return false
        }
    }

    private static func choices(_ presets: [Duration], adding stored: Duration) -> [Duration] {
        presets.contains(stored) ? presets : (presets + [stored]).sorted()
    }
}
