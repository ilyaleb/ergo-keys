import Foundation

/// Turns keys bound to "Act as Fn key" into Apple's real Fn/Globe key, using macOS's
/// built-in key remapping (`hidutil`), limited to this one keyboard.
///
/// A `CGEvent` can only set the Fn flag on other key presses; it can't trigger the
/// Fn/Globe key's own actions. A system-level mapping can.
enum KeyRemapper {
    /// Apple vendor "top case" page 0xFF, usage 0x03: the Fn/Globe key.
    private static let appleFn: UInt64 = 0xFF_0000_0003

    static func apply(_ config: Config) {
        let mappings: [[String: UInt64]] = KeyID.allCases.compactMap { key in
            guard config.binding(for: key).kind == .fn, let usage = key.consumerUsage else { return nil }
            return [
                "HIDKeyboardModifierMappingSrc": (UInt64(HIDPage.consumer) << 32) | UInt64(usage),
                "HIDKeyboardModifierMappingDst": appleFn,
            ]
        }
        set(mappings, config: config)
    }

    /// Removes our mappings, e.g. on quit.
    static func clear(_ config: Config) {
        set([], config: config)
    }

    private static func set(_ mappings: [[String: UInt64]], config: Config) {
        let matching = ["VendorID": config.vendorID, "ProductID": config.productID]
        guard let matchingJSON = json(matching),
              let setJSON = json(["UserKeyMapping": mappings])
        else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = ["property", "--matching", matchingJSON, "--set", setJSON]
        process.standardOutput = FileHandle.nullDevice
        let errors = Pipe()
        process.standardError = errors
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                NSLog("ErgoKeys: hidutil failed (\(process.terminationStatus)): \(message)")
            }
        } catch {
            NSLog("ErgoKeys: could not run hidutil: \(error)")
        }
    }

    private static func json(_ object: Any) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
