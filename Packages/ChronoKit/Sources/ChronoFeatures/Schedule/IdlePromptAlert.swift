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
                ForEach(IdleChoice.allCases, id: \.self) { choice in
                    Button(ReminderStrings.action(choice), role: choice == .keep ? .cancel : nil) {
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
