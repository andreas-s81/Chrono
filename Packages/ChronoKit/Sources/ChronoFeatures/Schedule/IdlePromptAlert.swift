import ChronoCore
import SwiftUI

/// The idle question as an alert on the main window. The composition root attaches it to the window's root.
public struct IdlePromptAlert: ViewModifier {
    @Environment(\.locale) private var locale
    private let model: IdlePromptViewModel

    public init(model: IdlePromptViewModel) {
        self.model = model
    }

    public func body(content: Content) -> some View {
        content
            .task { await model.run() }
            .alert(ReminderStrings.idleTitle, isPresented: isPresented, presenting: model.prompt) { question in
                // After a night away Stop comes first, so it is the default button (spec automation D6).
                ForEach(question.choices, id: \.self) { choice in
                    Button(model.title(choice, for: question, locale: locale), role: choice == .keep ? .cancel : nil) {
                        Task { await model.choose(choice, for: question) }
                    }
                }
            } message: { _ in
                Text(model.message(locale: locale))
            }
    }

    /// Closing is done by the buttons and by the automation; the alert itself never decides.
    private var isPresented: Binding<Bool> {
        Binding(get: { model.prompt != nil }, set: { _ in })
    }
}
