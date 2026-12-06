import Carbon.HIToolbox
import ChronoCore

/// The global shortcut through Carbon's `RegisterEventHotKey`, which needs no permission and no entitlement
/// (spec menu-bar D2). Talks to the window server, so it is checked by hand.
@MainActor
public final class CarbonHotKeyRegistrar: HotKeyRegistrar {
    /// "CHRN", and the one hot key's number.
    nonisolated static let hotKeyID = EventHotKeyID(signature: 0x4348_524E, id: 1)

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
            UInt32(kVK_Space), UInt32(modifiers), Self.hotKeyID,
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
            { _, event, context in
                // Only Chrono's own hot key: any other one on the app target is left to whoever registered it.
                guard let context, let event, CarbonHotKeyRegistrar.isOwnHotKey(event) else {
                    return OSStatus(eventNotHandledErr)
                }
                let registrar = Unmanaged<CarbonHotKeyRegistrar>.fromOpaque(context).takeUnretainedValue()
                // Carbon delivers application events on the main thread.
                MainActor.assumeIsolated { registrar.action?() }
                return noErr
            }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        return status == noErr
    }

    /// Whether a hot-key event carries Chrono's id.
    nonisolated static func isOwnHotKey(_ event: EventRef) -> Bool {
        var pressed = EventHotKeyID()
        let status = GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &pressed)
        return status == noErr && isOwnHotKey(pressed)
    }

    nonisolated static func isOwnHotKey(_ pressed: EventHotKeyID) -> Bool {
        pressed.signature == hotKeyID.signature && pressed.id == hotKeyID.id
    }

    /// The Carbon modifier mask for a choice; `nil` for `.off`, which registers nothing.
    nonisolated static func modifiers(of choice: HotKeyChoice) -> Int? {
        switch choice {
        case .optionSpace: optionKey
        case .optionShiftSpace: optionKey | shiftKey
        case .controlShiftSpace: controlKey | shiftKey
        case .controlOptionCommandSpace: controlKey | optionKey | cmdKey
        case .off: nil
        }
    }
}
