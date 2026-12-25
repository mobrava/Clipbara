import Carbon.HIToolbox
import CoreGraphics

/// Finds the physical key that produces "v" or "c" while Command is held.
///
/// Apps match ⌘V by the character, not the key position, so a fixed key code
/// sends ⌘. on Dvorak. Translating with Command held also covers layouts such
/// as "Dvorak - QWERTY ⌘" that switch to QWERTY only while Command is down.
enum PasteKeyCode {
    static let qwertyC = CGKeyCode(kVK_ANSI_C)
    static let qwertyV = CGKeyCode(kVK_ANSI_V)

    /// Returns the first key code whose Command layer types the requested letter, checking the
    /// QWERTY position first. Falls back to the QWERTY position.
    static func find(in layouts: [(CGKeyCode) -> String?], copying: Bool = false) -> CGKeyCode {
        let preferred = copying ? qwertyC : qwertyV
        let letter = copying ? "c" : "v"
        for translate in layouts {
            if translate(preferred)?.lowercased() == letter { return preferred }
            for code in 0..<CGKeyCode(128) where code != preferred {
                if translate(code)?.lowercased() == letter { return code }
            }
        }
        return preferred
    }

    /// The key for the current keyboard layout. Input methods such as Korean
    /// may not type Latin letters, so the ASCII capable layout is tried next.
    @MainActor
    static func current(copying: Bool = false) -> CGKeyCode {
        let sources = [
            TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
        ]
        let layouts = sources.compactMap { $0.flatMap(translator(for:)) }
        return find(in: layouts, copying: copying)
    }

    private static func translator(for source: TISInputSource) -> ((CGKeyCode) -> String?)? {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        let keyboardType = UInt32(LMGetKbdType())
        let commandState = UInt32((cmdKey >> 8) & 0xFF)

        return { code in
            data.withUnsafeBytes { buffer -> String? in
                guard let layout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
                    return nil
                }
                var deadKeyState: UInt32 = 0
                var length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout,
                    code,
                    UInt16(kUCKeyActionDown),
                    commandState,
                    keyboardType,
                    OptionBits(kUCKeyTranslateNoDeadKeysBit),
                    &deadKeyState,
                    chars.count,
                    &length,
                    &chars
                )
                guard status == noErr, length > 0 else { return nil }
                return String(utf16CodeUnits: chars, count: length)
            }
        }
    }
}
