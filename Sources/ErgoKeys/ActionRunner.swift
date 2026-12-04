import AppKit

enum ActionRunner {
    static func run(_ binding: KeyBinding, browserBundleID: String) {
        switch binding.kind {
        case .none, .fn:
            // Fn is handled by the system through the hidutil mapping (see KeyRemapper).
            break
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
}
