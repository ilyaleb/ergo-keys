import Foundation

/// Turns keys bound to "Act as Fn key" into Apple's real Fn/Globe key, and keys bound to
/// "Act as Backspace" into Backspace, using macOS's built-in key remapping (`hidutil`),
/// limited to this one keyboard. Remapped keys behave like real keys, including auto-repeat.
///
/// A `CGEvent` can only set the Fn flag on other key presses; it can't trigger the
/// Fn/Globe key's own actions. A system-level mapping can.
enum KeyRemapper {
    /// Apple vendor "top case" page 0xFF, usage 0x03: the Fn/Globe key.
    private static let appleFn: UInt64 = 0xFF_0000_0003
    /// Keyboard page 0x07, usage 0x2A: Backspace (Delete on a Mac).
    private static let backspace: UInt64 = 0x7_0000_002A

    static func apply(_ config: Config) {
        let mappings: [[String: UInt64]] = KeyID.allCases.compactMap { key in
            guard let hid = key.hidUsage else { return nil }
            let destination: UInt64
            switch config.binding(for: key).kind {
            case .fn: destination = appleFn
            case .backspace: destination = backspace
            default: return nil
            }
            return [
                "HIDKeyboardModifierMappingSrc": (UInt64(hid.page) << 32) | UInt64(hid.usage),
                "HIDKeyboardModifierMappingDst": destination,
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
