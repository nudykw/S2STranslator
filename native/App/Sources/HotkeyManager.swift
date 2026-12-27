import Carbon.HIToolbox
import Foundation

/// Global hotkey ⌥⌘T (decision P02_06 / Q5). Carbon `RegisterEventHotKey`
/// needs no Accessibility permission (unlike NSEvent global monitors).
final class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    var onPress: (() -> Void)?

    init() {}

    func register(keyCode: UInt32 = UInt32(kVK_ANSI_T), modifiers: UInt32 = UInt32(cmdKey | optionKey)) {
        guard hotKeyRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                // Carbon delivers hot-key events on the main thread.
                manager.onPress?()
                return noErr
            },
            1,
            &eventType,
            selfPointer,
            &handlerRef
        )
        var hotKeyID = EventHotKeyID(signature: OSType(0x5332_5354), id: 1)  // "S2ST"
        RegisterEventHotKey(
            keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef
        )
        _ = hotKeyID
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}
