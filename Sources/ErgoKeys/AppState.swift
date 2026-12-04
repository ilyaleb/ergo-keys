import AppKit
import IOKit.hid
import ServiceManagement

@MainActor
final class AppState: ObservableObject {
    @Published var config: Config {
        didSet {
            guard config != oldValue else { return }
            ConfigFile.save(config)
            if remappedKeys(config) != remappedKeys(oldValue) {
                KeyRemapper.apply(config)
            }
            fnLayer.isEnabled = config.fnLayer
            startServices()
        }
    }
    @Published private(set) var lastEvent = "none yet"
    @Published private(set) var hasAccess = false
    @Published private(set) var isListening = false
    /// The Fn layer is wanted but can't run until Accessibility is granted.
    @Published private(set) var fnLayerNeedsAccess = false
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let listener: HIDListener
    private let fnLayer = FnLayer()
    private var retryTimer: Timer?

    init() {
        let config = ConfigFile.load()
        self.config = config
        listener = HIDListener(vendorID: config.vendorID, productID: config.productID)
        fnLayer.isEnabled = config.fnLayer

        listener.onKey = { [weak self] key, pressed in
            MainActor.assumeIsolated { self?.handle(key, pressed: pressed) }
        }
        listener.onRaw = { [weak self] page, usage, value in
            // Show presses only; a release (value 0) right after would hide them.
            guard value != 0 else { return }
            MainActor.assumeIsolated {
                self?.lastEvent = Self.describe(page: page, usage: usage, value: value)
            }
        }
        listener.onDeviceConnected = { [weak self] in
            // A replugged keyboard loses its hidutil mapping; set it again.
            MainActor.assumeIsolated {
                guard let self else { return }
                KeyRemapper.apply(self.config)
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                KeyRemapper.clear(self.config)
            }
        }

        HIDListener.requestAccess()
        if wantsFnLayer {
            FnLayer.hasAccess(prompt: true)
        }
        startServices()
        KeyRemapper.apply(config)
    }

    private var wantsFnLayer: Bool {
        config.fnLayer && !fnKeys(config).isEmpty
    }

    /// Opens the keyboard and starts the Fn layer. Until Input Monitoring and Accessibility
    /// are granted, retries every 2 seconds.
    func startServices() {
        hasAccess = HIDListener.checkAccess()
        if !isListening {
            isListening = listener.open() == kIOReturnSuccess
        }
        fnLayerNeedsAccess = wantsFnLayer && !fnLayer.start()

        let done = isListening && !fnLayerNeedsAccess
        if done {
            retryTimer?.invalidate()
            retryTimer = nil
        } else if retryTimer == nil {
            retryTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.startServices() }
            }
        }
    }

    /// "Calculator (0x000C:0x0192)", or "Unknown key (…)" for codes ErgoKeys doesn't know.
    private static func describe(page: UInt32, usage: UInt32, value: Int) -> String {
        let code = String(format: "0x%04X:0x%04X", page, usage)
        let name: String
        if page == HIDPage.microsoftVendor && usage == favoritesBitfieldUsage {
            name = KeyID.favoriteKeys.filter { value & $0.favoriteBit! != 0 }.map(\.title)
                .joined(separator: " + ")
            return "\(name) (\(code), bit 0x\(String(value, radix: 16)))"
        }
        name = KeyID.from(page: page, usage: usage)?.title ?? "Unknown key"
        return "\(name) (\(code))"
    }

    private func handle(_ key: KeyID, pressed: Bool) {
        let binding = config.binding(for: key)
        if binding.kind == .fn || !pressed {
            fnLayer.setFnKey(key, held: pressed && binding.kind == .fn)
        }
        if pressed {
            ActionRunner.run(binding, browserBundleID: config.browserBundleID)
        }
    }

    private func fnKeys(_ config: Config) -> Set<KeyID> {
        Set(KeyID.allCases.filter { config.binding(for: $0).kind == .fn })
    }

    private func remappedKeys(_ config: Config) -> [KeyID: ActionKind] {
        var result: [KeyID: ActionKind] = [:]
        for key in KeyID.allCases where config.binding(for: key).kind.isRemap {
            result[key] = config.binding(for: key).kind
        }
        return result
    }

    func binding(for key: KeyID) -> KeyBinding {
        config.binding(for: key)
    }

    func setBinding(_ binding: KeyBinding, for key: KeyID) {
        config.bindings[key.rawValue] = binding
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("ErgoKeys: launch at login change failed: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func openConfigFile() {
        NSWorkspace.shared.activateFileViewerSelecting([ConfigFile.url])
    }
}
