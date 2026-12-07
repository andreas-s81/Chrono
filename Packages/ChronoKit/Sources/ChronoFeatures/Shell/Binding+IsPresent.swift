import SwiftUI

extension Binding where Value == Bool {
    /// `true` while `optional` holds a value; dismissing (setting `false`) clears it. For an alert that presents
    /// something optional.
    init<Wrapped>(isPresent optional: Binding<Wrapped?>) {
        self.init(get: { optional.wrappedValue != nil }, set: { if !$0 { optional.wrappedValue = nil } })
    }
}
