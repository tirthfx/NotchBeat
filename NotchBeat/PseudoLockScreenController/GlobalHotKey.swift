import AppKit
import Carbon.HIToolbox

/// A process-global hotkey via Carbon's `RegisterEventHotKey` — the standard,
/// permission-free way for a menu-bar (LSUIElement) agent to get a system-wide
/// shortcut. NSEvent global monitors would need Accessibility / Input
/// Monitoring permission and can't consume the event; RegisterEventHotKey
/// needs neither and fires regardless of which app is focused.
final class GlobalHotKey {
    struct Combo {
        let keyCode: UInt32
        let modifiers: UInt32

        /// ⌃⌘L — toggle the lock-screen surface (PRD §3.2 trigger).
        static let toggleLockScreen = Combo(
            keyCode: UInt32(kVK_ANSI_L),
            modifiers: UInt32(controlKey | cmdKey)
        )
    }

    private var ref: EventHotKeyRef?
    private let id: UInt32
    private let callback: () -> Void

    // Carbon dispatches to a C function pointer with no captured context, so we
    // route hotkey presses back to instances through a shared id → instance map.
    private static var registry: [UInt32: GlobalHotKey] = [:]
    private static var nextID: UInt32 = 1
    private static var handlerInstalled = false
    private static let signature: OSType = 0x4E_54_42_54 // 'NTBT'

    init(_ combo: Combo, callback: @escaping () -> Void) {
        self.callback = callback
        self.id = GlobalHotKey.nextID
        GlobalHotKey.nextID += 1
        GlobalHotKey.registry[id] = self

        GlobalHotKey.installDispatchHandlerIfNeeded()
        let hotKeyID = EventHotKeyID(signature: GlobalHotKey.signature, id: id)
        RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        GlobalHotKey.registry[id] = nil
    }

    private static func installDispatchHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        handlerInstalled = true

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var hkID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkID
                )
                if status == noErr {
                    let targetID = hkID.id
                    DispatchQueue.main.async {
                        GlobalHotKey.registry[targetID]?.callback()
                    }
                }
                return noErr
            },
            1,
            &spec,
            nil,
            nil
        )
    }
}
