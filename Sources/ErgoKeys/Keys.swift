import Foundation

/// HID usage pages used by the Microsoft Natural Ergonomic Keyboard 4000.
enum HIDPage {
    static let keyboard: UInt32 = 0x07
    static let consumer: UInt32 = 0x0C
    static let microsoftVendor: UInt32 = 0xFF00
}

/// Microsoft packs the five "My Favorites" keys into one vendor usage as a bit field.
let favoritesBitfieldUsage: UInt32 = 0xFF05

/// The extra keys we know about. The raw value is used as the key in config.json.
enum KeyID: String, CaseIterable, Codable, Identifiable {
    case fav1, fav2, fav3, fav4, fav5
    case mail, calculator, home, search, back, forward, favorites
    case zoomUp, zoomDown
    case keypadLeftParen, keypadRightParen, keypadBackspace

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fav1: return "Favorite 1"
        case .fav2: return "Favorite 2"
        case .fav3: return "Favorite 3"
        case .fav4: return "Favorite 4"
        case .fav5: return "Favorite 5"
        case .mail: return "Mail"
        case .calculator: return "Calculator"
        case .home: return "Home"
        case .search: return "Search"
        case .back: return "Back"
        case .forward: return "Forward"
        case .favorites: return "Favorites (star)"
        case .zoomUp: return "Zoom rocker up (+)"
        case .zoomDown: return "Zoom rocker down (−)"
        case .keypadLeftParen: return "Keypad ("
        case .keypadRightParen: return "Keypad )"
        case .keypadBackspace: return "Keypad ⌫"
        }
    }

    /// Bit inside the 0xFF00:0xFF05 bit field, for the Favorites 1–5 keys.
    var favoriteBit: Int? {
        switch self {
        case .fav1: return 0x01
        case .fav2: return 0x02
        case .fav3: return 0x04
        case .fav4: return 0x08
        case .fav5: return 0x10
        default: return nil
        }
    }

    /// HID page and usage for the keys that send a real key code.
    var hidUsage: (page: UInt32, usage: UInt32)? {
        switch self {
        case .mail: return (HIDPage.consumer, 0x18A)
        case .calculator: return (HIDPage.consumer, 0x192)
        case .home: return (HIDPage.consumer, 0x223)
        case .search: return (HIDPage.consumer, 0x221)
        case .back: return (HIDPage.consumer, 0x224)
        case .forward: return (HIDPage.consumer, 0x225)
        case .favorites: return (HIDPage.consumer, 0x182)
        case .zoomUp: return (HIDPage.consumer, 0x22D)
        case .zoomDown: return (HIDPage.consumer, 0x22E)
        // Keys above the number pad that macOS ignores ("=" works on its own).
        case .keypadLeftParen: return (HIDPage.keyboard, 0xB6)
        case .keypadRightParen: return (HIDPage.keyboard, 0xB7)
        case .keypadBackspace: return (HIDPage.keyboard, 0xBB)
        default: return nil
        }
    }

    /// Only real key codes can be remapped by hidutil (Fn, Backspace); the Favorites bit field cannot.
    var supportsRemap: Bool { hidUsage != nil }

    static func from(page: UInt32, usage: UInt32) -> KeyID? {
        allCases.first { $0.hidUsage?.page == page && $0.hidUsage?.usage == usage }
    }

    static var favoriteKeys: [KeyID] { allCases.filter { $0.favoriteBit != nil } }

    /// Keyboard-page usages ErgoKeys reads. Every other key on that page (normal typing) is skipped.
    static let keyboardPageUsages: Set<UInt32> = Set(
        allCases.compactMap { $0.hidUsage?.page == HIDPage.keyboard ? $0.hidUsage?.usage : nil })
}
