import ChronoCore
import Foundation
import Observation

/// The main window's version of the idle question (spec schedule D11). The notification asks the same; the first
/// answer wins, and the automation closes the other.
@MainActor
@Observable
public final class IdlePromptViewModel {
    public private(set) var prompt: IdlePrompt?

    private let automation: ScheduleAutomation
    private let calendar: Calendar

    public init(automation: ScheduleAutomation, calendar: Calendar) {
        self.automation = automation
        self.calendar = calendar
    }

    /// Follows the open question until cancelled.
    public func run() async {
        for await new in await automation.prompts() {
            prompt = new
        }
    }

    public func message(locale: Locale) -> String {
        prompt.map { ReminderStrings.message($0, calendar: calendar, locale: locale) } ?? ""
    }

    /// The button for `choice` on `question`.
    public func title(_ choice: IdleChoice, for question: IdlePrompt, locale: Locale) -> String {
        ReminderStrings.button(choice, for: question, calendar: calendar, locale: locale)
    }

    /// Answers `question`, which the alert captured when it appeared.
    public func choose(_ choice: IdleChoice, for question: IdlePrompt) async {
        if prompt?.id == question.id { prompt = nil }
        await automation.answer(IdleAnswer(promptID: question.id, choice: choice))
    }
}
