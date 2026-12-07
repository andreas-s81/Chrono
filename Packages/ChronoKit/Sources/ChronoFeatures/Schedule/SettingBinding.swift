import ChronoCore
import SwiftUI

extension ScheduleScreenViewModel {
    /// A binding to one stored setting whose every change is written at once (spec schedule D1).
    func binding<Value: Sendable>(_ path: WritableKeyPath<ScheduleSettings, Value> & Sendable) -> Binding<Value> {
        Binding(
            get: { self.settings[keyPath: path] },
            set: { value in Task { await self.apply { $0[keyPath: path] = value } } })
    }
}

extension ScheduleScreenViewModel {
    /// What a text field calls when it gains or loses focus: losing it stores what was typed (D1).
    func fieldFocus(_ field: Field) -> (Bool) -> Void {
        { isFocused in
            if isFocused {
                self.editingField = field
            } else {
                if self.editingField == field { self.editingField = nil }
                Task { await self.commit(field) }
            }
        }
    }
}
