import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section("Browser for URLs") {
                TextField("Bundle ID", text: $state.config.browserBundleID)
                    .help("com.google.Chrome, com.apple.Safari, org.mozilla.firefox, …")
            }

            Section {
                Toggle("Fn + F1–F12 work like on a Mac keyboard", isOn: $state.config.fnLayer)
            } header: {
                Text("Fn layer")
            } footer: {
                Text("While a key set to “Act as Fn key” is held: F1/F2 brightness, F3 Mission Control, F4 Spotlight, F7–F9 media, F10–F12 volume. Needs Accessibility permission and F Lock on.")
                    .foregroundStyle(.secondary)
            }

            Section("Keys") {
                ForEach(KeyID.allCases) { key in
                    KeyRow(key: key, binding: Binding(
                        get: { state.binding(for: key) },
                        set: { state.setBinding($0, for: key) }
                    ))
                }
            }

            Section {
                LabeledContent("Last key pressed", value: state.lastEvent)
            } footer: {
                Text("Press an extra key to see its HID code here. Normal typing is never shown.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 620, height: 680)
    }
}

private struct KeyRow: View {
    let key: KeyID
    @Binding var binding: KeyBinding

    private var kinds: [ActionKind] {
        ActionKind.allCases.filter { !$0.isRemap || key.supportsRemap }
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(key.title)
                .frame(width: 150, alignment: .leading)

            Picker("", selection: $binding.kind) {
                ForEach(kinds) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .frame(width: 170)

            switch binding.kind {
            case .openURL:
                TextField("https://…", text: $binding.value)
            case .openApp:
                TextField("/Applications/App.app or bundle id", text: $binding.value)
                Button("Choose…", action: chooseApp)
            case .typeText:
                TextField("Text to type", text: $binding.value)
            case .fn:
                Text("Held key acts as Fn/Globe")
                    .foregroundStyle(.secondary)
                Spacer()
            case .backspace:
                Text("Deletes like the Backspace key")
                    .foregroundStyle(.secondary)
                Spacer()
            case .none:
                Spacer()
            }
        }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url {
            binding.value = url.path
        }
    }
}
