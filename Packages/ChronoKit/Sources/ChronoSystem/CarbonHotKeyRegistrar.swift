import Carbon.HIToolbox
import ChronoCore

/// The global shortcut through Carbon's `RegisterEventHotKey`, which needs no permission and no entitlement
/// (spec menu-bar D2). Talks to the window server, so it is checked by hand.
@MainActor
public final class CarbonHotKeyRegistrar: HotKeyRegistrar {
    /// "CHRN", and the one hot key's number.
    private static let signature: OSType = 0x4348_524E
    private static let identifier: UInt32 = 1

    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var action: (@MainActor () -> Void)?

    public init() {}

    isolated deinit {
        unregister()
        if let handler { RemoveEventHandler(handler) }
    }

    public func register(_ choice: HotKeyChoice, action: @escaping @MainActor () -> Void) -> Bool {
        unregister()
        guard let modifiers = Self.modifiers(of: choice) else { return true }
        self.action = action
        guard installHandler() else { return false }
        var registered: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_Space), UInt32(modifiers), EventHotKeyID(signature: Self.signature, id: Self.identifier),
            GetApplicationEventTarget(), 0, &registered)
        guard status == noErr else {
            LogCategory.app.logger.error("Registering the global shortcut failed: \(status, privacy: .public)")
            return false
        }
        hotKey = registered
        return true
    }

    private func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        action = nil
    }

    private func installHandler() -> Bool {
        guard handler == nil else { return true }
        var pressed = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, context in
                guard let context else { return OSStatus(eventNotHandledErr) }
                let registrar = Unmanaged<CarbonHotKeyRegistrar>.fromOpaque(context).takeUnretainedValue()
                // Carbon delivers application events on the main thread.
                MainActor.assumeIsolated { registrar.action?() }
                return noErr
            }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        return status == noErr
    }

    private static func modifiers(of choice: HotKeyChoice) -> Int? {
        switch choice {
        case .optionSpace: optionKey
        case .optionShiftSpace: optionKey | shiftKey
        case .controlShiftSpace: controlKey | shiftKey
        case .controlOptionCommandSpace: controlKey | optionKey | cmdKey
        case .off: nil
        }
    }
}
