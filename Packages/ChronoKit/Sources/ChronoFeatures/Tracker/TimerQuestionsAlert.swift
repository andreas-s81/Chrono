import ChronoCore
import SwiftUI

/// The lunch, too-short and discard questions, and timer failures, on the main window's root, so they appear
/// whichever screen is shown (spec tracker D8). The composition root attaches it.
public struct TimerQuestionsAlert: ViewModifier {
    @Environment(\.locale) private var locale
    private let model: TimerControlsViewModel

    public init(model: TimerControlsViewModel) {
        self.model = model
    }

    private var words: TimerQuestionWords { TimerQuestionWords(locale: locale) }

    public func body(content: Content) -> some View {
        content
            .alert(
                model.question.map(words.title) ?? "", isPresented: isAsking, presenting: model.question
            ) { question in
                ForEach(question.answers, id: \.self) { answer in
                    Button(words.label(of: answer, in: question), role: words.role(of: answer)) {
                        Task { await model.answer(answer, to: question) }
                    }
                }
            } message: { question in
                Text(words.message(of: question))
            }
            .alert(
                TrackerStrings.failureTitle,
                isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } }),
                presenting: model.failure
            ) { _ in
            } message: { failure in
                Text(failure)
            }
    }

    /// Buttons close the question; the alert itself never answers it.
    private var isAsking: Binding<Bool> {
        Binding(get: { model.question != nil }, set: { _ in })
    }
}

/// The words and roles of a timer question, shared by the main window's alert and the menu-bar panel.
struct TimerQuestionWords {
    let locale: Locale

    private func compact(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.compact.locale(locale))
    }

    func title(_ question: TimerQuestion) -> String {
        switch question.kind {
        case .lunch(let lunch, _): TrackerStrings.lunchTitle(compact(lunch.duration))
        case .tooShort: TrackerStrings.tooShortTitle
        case .discard: TrackerStrings.discardTitle
        }
    }

    func message(of question: TimerQuestion) -> String {
        switch question.kind {
        case .lunch(let lunch, let worked):
            TrackerStrings.lunchMessage(worked: compact(worked), deduction: compact(lunch.duration))
        case .tooShort: TrackerStrings.tooShortMessage(compact(TimerRules.minimumCommittable))
        case .discard: TrackerStrings.discardMessage
        }
    }

    func label(of answer: TimerQuestion.Answer, in question: TimerQuestion) -> String {
        switch answer {
        case .deduct:
            if case .lunch(let lunch, _) = question.kind { TrackerStrings.deduct(compact(lunch.duration)) } else { "" }
        case .keepFullTime: TrackerStrings.keepFullTime
        case .discard: TrackerStrings.discard
        case .cancel: question.kind == .tooShort ? TrackerStrings.keepRunning : TrackerStrings.cancel
        }
    }

    func role(of answer: TimerQuestion.Answer) -> ButtonRole? {
        switch answer {
        case .cancel: .cancel
        case .discard: .destructive
        case .deduct, .keepFullTime: nil
        }
    }
}
