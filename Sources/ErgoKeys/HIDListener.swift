import Foundation
import IOKit.hid

/// Reads raw HID input from the keyboard's extra keys.
///
/// Opens the device without seizing it, so normal typing is untouched. Values on the
/// regular keyboard page (0x07) are ignored and never logged.
final class HIDListener {
    /// A known extra key was pressed (true) or released (false).
    var onKey: ((KeyID, Bool) -> Void)?
    /// Every non-keyboard value (page, usage, value), for the "last key" display.
    var onRaw: ((UInt32, UInt32, Int) -> Void)?
    var onDeviceConnected: (() -> Void)?

    private let manager: IOHIDManager
    private var lastFavoriteBits = 0

    init(vendorID: Int, productID: Int) {
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

        let matching: [String: Any] = [
            kIOHIDVendorIDKey: vendorID,
            kIOHIDProductIDKey: productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputValueCallback(manager, { context, _, _, value in
            guard let context else { return }
            Unmanaged<HIDListener>.fromOpaque(context).takeUnretainedValue().handle(value)
        }, context)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, _ in
            guard let context else { return }
            Unmanaged<HIDListener>.fromOpaque(context).takeUnretainedValue().onDeviceConnected?()
        }, context)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    static func checkAccess() -> Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    /// Shows the Input Monitoring prompt the first time; returns whether access is granted.
    @discardableResult
    static func requestAccess() -> Bool {
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    /// Starts receiving input. Fails with kIOReturnNotPermitted until Input Monitoring is granted.
    func open() -> IOReturn {
        IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let page = IOHIDElementGetUsagePage(element)
        let usage = IOHIDElementGetUsage(element)

        // Skip ordinary typing and generic desktop controls; only the few extra
        // keyboard-page keys ErgoKeys handles get through.
        guard page != 0x01 else { return }
        guard page != HIDPage.keyboard || KeyID.keyboardPageUsages.contains(usage) else { return }
        // Large vendor blobs are not integers.
        guard IOHIDValueGetLength(value) <= 4 else { return }
        let intValue = IOHIDValueGetIntegerValue(value)

        // Empty slots of array elements.
        guard usage != 0, usage != 0xFFFF_FFFF else { return }

        onRaw?(page, usage, intValue)

        if page == HIDPage.microsoftVendor && usage == favoritesBitfieldUsage {
            let changed = intValue ^ lastFavoriteBits
            lastFavoriteBits = intValue
            for key in KeyID.favoriteKeys where changed & key.favoriteBit! != 0 {
                onKey?(key, intValue & key.favoriteBit! != 0)
            }
            return
        }

        if let key = KeyID.from(page: page, usage: usage) {
            onKey?(key, intValue != 0)
        }
    }
}
