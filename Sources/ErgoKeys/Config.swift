import Foundation

enum ActionKind: String, Codable, CaseIterable, Identifiable {
    case none
    case openURL
    case openApp
    case typeText
    case fn
    case backspace

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Nothing"
        case .openURL: return "Open URL in browser"
        case .openApp: return "Open app"
        case .typeText: return "Type text"
        case .fn: return "Act as Fn key"
        case .backspace: return "Act as Backspace"
        }
    }

    /// Kinds done by remapping the key in macOS (hidutil) rather than by ErgoKeys on a key press.
    var isRemap: Bool { self == .fn || self == .backspace }
}

struct KeyBinding: Codable, Equatable {
    var kind: ActionKind
    /// URL for `.openURL`; app path or bundle id for `.openApp`; text for `.typeText`; unused otherwise.
    var value: String = ""
}

struct Config: Codable, Equatable {
    /// Browser used for `.openURL` actions.
    var browserBundleID: String = "com.google.Chrome"
    /// Keyboard to listen to. Defaults to the Natural Ergonomic Keyboard 4000.
    var vendorID: Int = 0x045E
    var productID: Int = 0x00DB
    /// While a key bound to Fn is held, F1–F12 do Mac actions (brightness, Mission Control, …).
    var fnLayer: Bool = true
    var bindings: [String: KeyBinding] = [:]

    init(bindings: [String: KeyBinding]) {
        self.bindings = bindings
    }

    /// Settings missing from an older config.json fall back to their defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        browserBundleID = try c.decodeIfPresent(String.self, forKey: .browserBundleID) ?? browserBundleID
        vendorID = try c.decodeIfPresent(Int.self, forKey: .vendorID) ?? vendorID
        productID = try c.decodeIfPresent(Int.self, forKey: .productID) ?? productID
        fnLayer = try c.decodeIfPresent(Bool.self, forKey: .fnLayer) ?? fnLayer
        bindings = try c.decodeIfPresent([String: KeyBinding].self, forKey: .bindings) ?? [:]
        // Keys added in a newer version get their default action.
        for (key, binding) in Config.default.bindings where bindings[key] == nil {
            bindings[key] = binding
        }
    }

    static let `default` = Config(bindings: [
        KeyID.fav1.rawValue: KeyBinding(kind: .openURL, value: "https://www.google.com"),
        KeyID.fav2.rawValue: KeyBinding(kind: .openURL, value: "https://github.com"),
        KeyID.fav3.rawValue: KeyBinding(kind: .openURL, value: "https://calendar.google.com"),
        KeyID.fav4.rawValue: KeyBinding(kind: .openURL, value: "https://www.youtube.com"),
        KeyID.fav5.rawValue: KeyBinding(kind: .openURL, value: "https://translate.google.com"),
        KeyID.mail.rawValue: KeyBinding(kind: .openURL, value: "https://mail.google.com"),
        KeyID.calculator.rawValue: KeyBinding(kind: .openApp, value: "/System/Applications/Calculator.app"),
        KeyID.zoomUp.rawValue: KeyBinding(kind: .fn),
        KeyID.zoomDown.rawValue: KeyBinding(kind: .fn),
        KeyID.keypadLeftParen.rawValue: KeyBinding(kind: .typeText, value: "("),
        KeyID.keypadRightParen.rawValue: KeyBinding(kind: .typeText, value: ")"),
        KeyID.keypadBackspace.rawValue: KeyBinding(kind: .backspace),
    ])

    func binding(for key: KeyID) -> KeyBinding {
        bindings[key.rawValue] ?? KeyBinding(kind: .none)
    }
}

/// Loads and saves config.json in ~/Library/Application Support/ErgoKeys.
enum ConfigFile {
    static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ErgoKeys", isDirectory: true)
        return dir.appendingPathComponent("config.json")
    }

    static func load() -> Config {
        guard let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(Config.self, from: data)
        else {
            save(.default)
            return .default
        }
        return config
    }

    static func save(_ config: Config) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(config).write(to: url, options: .atomic)
        } catch {
            NSLog("ErgoKeys: failed to save config: \(error)")
        }
    }
}
