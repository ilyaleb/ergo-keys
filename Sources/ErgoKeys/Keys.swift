import Foundation

/// HID usage pages used by the Microsoft Natural Ergonomic Keyboard 4000.
enum HIDPage {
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

    /// Consumer-page usage for the keys that send standard media codes.
    var consumerUsage: UInt32? {
        switch self {
        case .mail: return 0x18A
        case .calculator: return 0x192
        case .home: return 0x223
        case .search: return 0x221
        case .back: return 0x224
        case .forward: return 0x225
        case .favorites: return 0x182
        case .zoomUp: return 0x22D
        case .zoomDown: return 0x22E
        default: return nil
        }
    }

    /// Only real key usages can be remapped by hidutil; the Favorites bit field cannot.
    var supportsFn: Bool { consumerUsage != nil }

    static func fromConsumer(_ usage: UInt32) -> KeyID? {
        allCases.first { $0.consumerUsage == usage }
    }

    static var favoriteKeys: [KeyID] { allCases.filter { $0.favoriteBit != nil } }
}
