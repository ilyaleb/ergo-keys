import SwiftUI

@main
struct ErgoKeysApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        MenuBarExtra("ErgoKeys", systemImage: "keyboard") {
            MenuContent()
                .environmentObject(state)
        }
        .menuBarExtraStyle(.menu)

        Window("ErgoKeys Settings", id: "settings") {
            SettingsView()
                .environmentObject(state)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 720, height: 760)
        .defaultLaunchBehavior(.suppressed)
    }
}

struct MenuContent: View {
    @EnvironmentObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // Only show something here when ErgoKeys needs your attention.
        if !state.isListening {
            if !state.hasAccess {
                Text("Needs Input Monitoring permission")
                Button("Open Input Monitoring Settings…") { state.openInputMonitoringSettings() }
            } else {
                Text("Keyboard not connected")
                Button("Retry") { state.startServices() }
            }
        }
        if state.fnLayerNeedsAccess {
            Text("Fn + F-keys need Accessibility permission")
            Button("Open Accessibility Settings…") { state.openAccessibilitySettings() }
        }
        if !state.isListening || state.fnLayerNeedsAccess {
            Divider()
        }

        Button("Settings…") {
            openWindow(id: "settings")
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut(",")
        Button("Show Config File") { state.openConfigFile() }
        Toggle("Launch at Login", isOn: Binding(
            get: { state.launchAtLogin },
            set: { state.setLaunchAtLogin($0) }
        ))

        Divider()

        Button("Quit ErgoKeys") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
