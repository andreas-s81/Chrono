/// A `HotKeyRegistrar` that registers nothing: records the choices, and `press()` stands in for the keys.
public final class FakeHotKeyRegistrar: HotKeyRegistrar {
    public private(set) var choices: [HotKeyChoice] = []
    /// What the next registrations return.
    public var succeeds = true
    private var action: (@MainActor () -> Void)?

    public init() {}

    public func register(_ choice: HotKeyChoice, action: @escaping @MainActor () -> Void) -> Bool {
        choices.append(choice)
        self.action = succeeds && choice != .off ? action : nil
        return succeeds
    }

    public func press() {
        action?()
    }
}
