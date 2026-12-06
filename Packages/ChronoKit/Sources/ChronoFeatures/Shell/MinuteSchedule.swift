import SwiftUI

/// Once a minute while something on screen moves with time, and never otherwise (NFR AR7). One schedule type for
/// both, so the `TimelineView` and the state under it survive a timer starting or stopping.
struct MinuteSchedule: TimelineSchedule {
    let isActive: Bool

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        guard isActive else {
            var pending: Date? = startDate
            return AnyIterator {
                defer { pending = nil }
                return pending
            }
        }
        var minutes = EveryMinuteTimelineSchedule().entries(from: startDate, mode: mode).makeIterator()
        return AnyIterator { minutes.next() }
    }
}

extension TimelineSchedule where Self == MinuteSchedule {
    /// `.everyMinute` while `isActive`; a single entry otherwise.
    static func everyMinute(while isActive: Bool) -> MinuteSchedule { MinuteSchedule(isActive: isActive) }
}
