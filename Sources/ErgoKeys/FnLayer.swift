import AppKit
import ApplicationServices

/// The Mac action an F-key performs while a key bound to Fn is held,
/// matching the printed functions on a current Apple keyboard.
enum FnAction {
    case brightnessDown, brightnessUp
    case missionControl, spotlight
    case previousTrack, playPause, nextTrack
    case mute, volumeDown, volumeUp

    /// F5 (dictation) and F6 (Do Not Disturb) have no reliable public API, so they stay plain F-keys.
    init?(keyCode: Int64) {
        switch keyCode {
        case 122: self = .brightnessDown   // F1
        case 120: self = .brightnessUp     // F2
        case 99: self = .missionControl    // F3
        case 118: self = .spotlight        // F4
        case 98: self = .previousTrack     // F7
        case 100: self = .playPause        // F8
        case 101: self = .nextTrack        // F9
        case 109: self = .mute             // F10
        case 103: self = .volumeDown       // F11
        case 111: self = .volumeUp         // F12
        default: return nil
        }
    }

    /// Whether holding the F-key keeps repeating the action, like on an Apple keyboard.
    var repeats: Bool {
        switch self {
        case .brightnessDown, .brightnessUp, .volumeDown, .volumeUp: return true
        default: return false
        }
    }

    func perform() {
        switch self {
        case .brightnessDown: postMediaKey(3)
        case .brightnessUp: postMediaKey(2)
        case .previousTrack: postMediaKey(18)
        case .playPause: postMediaKey(16)
        case .nextTrack: postMediaKey(17)
        case .mute: postMediaKey(7)
        case .volumeDown: postMediaKey(1)
        case .volumeUp: postMediaKey(0)
        case .missionControl:
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: "/System/Applications/Mission Control.app"),
                configuration: NSWorkspace.OpenConfiguration())
        case .spotlight:
            postKeystroke(keyCode: 49, flags: .maskCommand) // ⌘Space
        }
    }

    /// Sends a media key (NX_KEYTYPE_* from IOKit's ev_keymap.h) the way Apple keyboards do.
    private func postMediaKey(_ keyType: Int) {
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: (keyType << 16) | (state << 8),
                data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    private func postKeystroke(keyCode: CGKeyCode, flags: CGEventFlags) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}

/// While a key bound to Fn is held, turns F1–F12 into Mac actions (Fn+F3 → Mission Control, …),
/// arrows into Home/End/Page Up/Page Down, and Backspace into forward delete.
///
/// macOS does this translation only for Apple keyboards. ErgoKeys knows when the rocker is
/// held from the raw HID input, and an event tap swaps the F-key press for the Mac action.
/// The event tap needs the Accessibility permission.
final class FnLayer {
    var isEnabled = true

    private var heldFnKeys = Set<KeyID>()
    /// F-keys whose press was replaced, so their release is swallowed too.
    private var swallowedKeyCodes = Set<Int64>()
    /// Arrow and Backspace keys whose press was turned into another key, so their release is too.
    private var translatedKeyCodes = Set<Int64>()

    /// Fn + key → key, as an Apple keyboard does it: arrows become Home/End/Page Up/Page Down,
    /// Backspace (labeled "delete" on a Mac) becomes forward delete.
    private static let navigationKeys: [Int64: CGKeyCode] = [
        123: 115, // ← → Home
        124: 119, // → → End
        126: 116, // ↑ → Page Up
        125: 121, // ↓ → Page Down
        51: 117,  // Backspace → Forward Delete
    ]
    private var tap: CFMachPort?

    var isRunning: Bool { tap != nil }

    @discardableResult
    static func hasAccess(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func setFnKey(_ key: KeyID, held: Bool) {
        if held {
            heldFnKeys.insert(key)
        } else {
            heldFnKeys.remove(key)
        }
    }

    /// Installs the event tap. Returns false until Accessibility is granted.
    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                return Unmanaged<FnLayer>.fromOpaque(context).takeUnretainedValue().handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        return true
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        case .keyUp:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            if translatedKeyCodes.remove(code) != nil, let target = Self.navigationKeys[code] {
                post(target, down: false, flags: event.flags)
                return nil
            }
            return swallowedKeyCodes.remove(code) != nil ? nil : Unmanaged.passUnretained(event)
        case .keyDown:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            guard isEnabled, !heldFnKeys.isEmpty else { return Unmanaged.passUnretained(event) }

            // Fn + Control + arrows is macOS's shortcut for arranging windows; leave it alone.
            if let target = Self.navigationKeys[code], !event.flags.contains(.maskControl) {
                translatedKeyCodes.insert(code)
                post(target, down: true, flags: event.flags) // auto-repeat presses come through here too
                return nil
            }

            guard let action = FnAction(keyCode: code) else { return Unmanaged.passUnretained(event) }
            swallowedKeyCodes.insert(code)
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if !isRepeat || action.repeats {
                // Act after the tap callback returns; posting events inside it can stall input.
                DispatchQueue.main.async { action.perform() }
            }
            return nil
        default:
            return Unmanaged.passUnretained(event)
        }
    }

    /// Sends a replacement key, keeping modifiers such as Shift so Shift + Fn + → still selects.
    private func post(_ keyCode: CGKeyCode, down: Bool, flags: CGEventFlags) {
        // Post after the tap callback returns; posting inside it can stall input.
        DispatchQueue.main.async {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}
