import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    private static let keyGroups: [(title: String, keys: [KeyID])] = [
        ("Favorites", [.fav1, .fav2, .fav3, .fav4, .fav5]),
        ("Media keys", [.mail, .calculator, .home, .search, .back, .forward, .favorites]),
        ("Zoom rocker", [.zoomUp, .zoomDown]),
        ("Above the number pad", [.keypadLeftParen, .keypadRightParen, .keypadBackspace]),
    ]

    var body: some View {
        Form {
            Section("Browser") {
                BrowserPicker(bundleID: $state.config.browserBundleID)
            }

            Section {
                Toggle("Fn + F-keys, arrows and Backspace work like on a Mac keyboard", isOn: $state.config.fnLayer)
            } header: {
                Text("Fn layer")
            } footer: {
                Text("While a key set to “Act as Fn key” is held: F1/F2 brightness, F3 Mission Control, F4 Spotlight, F7–F9 media, F10–F12 volume (F Lock on); ←/→ Home/End, ↑/↓ Page Up/Down, Backspace deletes forward. Needs Accessibility permission.")
                    .foregroundStyle(.secondary)
            }

            ForEach(Self.keyGroups, id: \.title) { group in
                Section(group.title) {
                    ForEach(group.keys) { key in
                        KeyRow(key: key, binding: Binding(
                            get: { state.binding(for: key) },
                            set: { state.setBinding($0, for: key) }
                        ))
                    }
                }
            }

            Section {
                LabeledContent("Last key pressed", value: state.lastEvent)
            } header: {
                Text("Troubleshooting")
            } footer: {
                Text("Press an extra key to see its name and HID code here. Only the extra keys show up; normal typing, F-keys and = are never shown.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 600, idealWidth: 720, minHeight: 420, idealHeight: 760)
    }
}

/// One line per key: name, action, and the action's detail.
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

            Picker("Action", selection: $binding.kind) {
                ForEach(kinds) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .frame(width: 190)

            detail
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch binding.kind {
        case .openURL:
            TextField("URL", text: $binding.value, prompt: Text("https://…"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .help(binding.value)
        case .openApp:
            AppChooser(value: $binding.value)
        case .typeText:
            TextField("Text", text: $binding.value, prompt: Text("Text to type"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
        case .fn:
            Text("Works as Fn/Globe while held")
                .foregroundStyle(.secondary)
        case .backspace:
            Text("Deletes like Backspace")
                .foregroundStyle(.secondary)
        case .none:
            EmptyView()
        }
    }
}

/// Shows the chosen app's icon and name, with a button to pick another.
private struct AppChooser: View {
    /// App path or bundle id, as stored in config.json.
    @Binding var value: String

    private var appURL: URL? {
        let value = value.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty else { return nil }
        if value.contains("/") {
            let path = (value as NSString).expandingTildeInPath
            return FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: value)
    }

    var body: some View {
        HStack(spacing: 8) {
            if let appURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
                    .resizable()
                    .frame(width: 18, height: 18)
                Text(FileManager.default.displayName(atPath: appURL.path).replacingOccurrences(of: ".app", with: ""))
                    .lineLimit(1)
                    .help(appURL.path)
            } else {
                Text(value.isEmpty ? "No app chosen" : "App not found")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Choose…", action: choose)
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = appURL?.deletingLastPathComponent() ?? URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url {
            value = url.path
        }
    }
}

/// Picks the browser for URLs from the apps that can open web links.
private struct BrowserPicker: View {
    @Binding var bundleID: String

    private struct Browser: Hashable {
        let bundleID: String
        let name: String
        let path: String
    }

    private var browsers: [Browser] {
        let urls = NSWorkspace.shared.urlsForApplications(toOpen: URL(string: "https://example.com")!)
        var seen = Set<String>()
        var result: [Browser] = []
        for url in urls {
            guard let id = Bundle(url: url)?.bundleIdentifier, seen.insert(id).inserted else { continue }
            let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            result.append(Browser(bundleID: id, name: name, path: url.path))
        }
        // Keep a browser set in config.json selectable even if macOS doesn't list it.
        if !seen.contains(bundleID) {
            result.append(Browser(bundleID: bundleID, name: bundleID, path: ""))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        Picker("Open URLs in", selection: $bundleID) {
            ForEach(browsers, id: \.bundleID) { browser in
                Label {
                    Text(browser.name)
                } icon: {
                    if !browser.path.isEmpty {
                        Image(nsImage: Self.smallIcon(browser.path))
                    }
                }
                .tag(browser.bundleID)
            }
        }
    }

    /// Menu items draw icons at their natural size, so scale them down first.
    private static func smallIcon(_ path: String) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }
}
