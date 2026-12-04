import AppKit
import IOKit.hid
import ServiceManagement

@MainActor
final class AppState: ObservableObject {
    @Published var config: Config {
        didSet {
            guard config != oldValue else { return }
            ConfigFile.save(config)
            if fnKeys(config) != fnKeys(oldValue) {
                KeyRemapper.apply(config)
            }
        }
    }
    @Published private(set) var lastEvent = "none yet"
    @Published private(set) var hasAccess = false
    @Published private(set) var isListening = false
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let listener: HIDListener
    private var retryTimer: Timer?

    init() {
        let config = ConfigFile.load()
        self.config = config
        listener = HIDListener(vendorID: config.vendorID, productID: config.productID)

        listener.onPress = { [weak self] key in
            MainActor.assumeIsolated { self?.handle(key) }
        }
        listener.onRaw = { [weak self] page, usage, value in
            MainActor.assumeIsolated {
                self?.lastEvent = String(format: "0x%04X:0x%04X = %d", page, usage, value)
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
        startListening()
        KeyRemapper.apply(config)
    }

    /// Opens the keyboard; until Input Monitoring is granted, retries every 2 seconds.
    func startListening() {
        hasAccess = HIDListener.checkAccess()
        isListening = listener.open() == kIOReturnSuccess
        if isListening {
            retryTimer?.invalidate()
            retryTimer = nil
        } else if retryTimer == nil {
            retryTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.startListening() }
            }
        }
    }

    private func handle(_ key: KeyID) {
        ActionRunner.run(config.binding(for: key), browserBundleID: config.browserBundleID)
    }

    private func fnKeys(_ config: Config) -> Set<KeyID> {
        Set(KeyID.allCases.filter { config.binding(for: $0).kind == .fn })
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

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func openConfigFile() {
        NSWorkspace.shared.activateFileViewerSelecting([ConfigFile.url])
    }
}
