import AppKit

enum ActionRunner {
    static func run(_ binding: KeyBinding, browserBundleID: String) {
        switch binding.kind {
        case .none, .fn, .backspace:
            // Remapped keys are handled by the system through hidutil (see KeyRemapper).
            break
        case .typeText:
            type(binding.value)
        case .openURL:
            guard let url = URL(string: binding.value.trimmingCharacters(in: .whitespaces)),
                  url.scheme != nil
            else {
                NSLog("ErgoKeys: invalid URL '\(binding.value)'")
                return
            }
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            if let browser = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browserBundleID) {
                NSWorkspace.shared.open([url], withApplicationAt: browser, configuration: config)
            } else {
                NSWorkspace.shared.open(url)
            }
        case .openApp:
            let value = binding.value.trimmingCharacters(in: .whitespaces)
            let appURL: URL? = value.contains("/")
                ? URL(fileURLWithPath: (value as NSString).expandingTildeInPath)
                : NSWorkspace.shared.urlForApplication(withBundleIdentifier: value)
            guard let appURL else {
                NSLog("ErgoKeys: app not found '\(value)'")
                return
            }
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    /// Types text as if from the keyboard, whatever the input language. Needs Accessibility.
    private static func type(_ text: String) {
        guard !text.isEmpty else { return }
        let utf16 = Array(text.utf16)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down) else { continue }
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
            event.post(tap: .cghidEventTap)
        }
    }
}
