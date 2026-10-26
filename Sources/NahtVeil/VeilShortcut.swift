import AppKit
import Carbon

/// A physical keyboard key and normalized Carbon modifiers; display names follow the layout.
struct VeilShortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32

    static let legacyDefault = VeilShortcut(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | cmdKey))
    static let preferred = VeilShortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(controlKey | cmdKey))
    private static let allowedModifiers = UInt32(controlKey | optionKey | shiftKey | cmdKey)
    private static let requiredModifiers = UInt32(controlKey | optionKey | cmdKey)

    var isValid: Bool {
        Self.keyNames[keyCode] != nil && modifiers & Self.requiredModifiers != 0 &&
            modifiers & ~Self.allowedModifiers == 0
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        for (carbon, cocoa) in Self.modifierPairs where modifiers & carbon != 0 { flags.insert(cocoa) }
        return flags
    }
    static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        modifierPairs.reduce(0) { value, pair in flags.contains(pair.1) ? value | pair.0 : value }
    }
    func matches(_ event: NSEvent) -> Bool {
        isValid && UInt32(event.keyCode) == keyCode && Self.carbonModifiers(event.modifierFlags) == modifiers
    }
    var displayString: String {
        var prefix = ""
        for (flag, symbol) in [(UInt32(controlKey), "⌃"), (UInt32(optionKey), "⌥"),
                               (UInt32(shiftKey), "⇧"), (UInt32(cmdKey), "⌘")] where modifiers & flag != 0 {
            prefix += symbol
        }
        let label = keyCode == UInt32(kVK_Space) ? "Space" : (Self.functionKeys[keyCode] != nil ? Self.keyNames[keyCode]! : keyCharacter.uppercased())
        return prefix + label
    }
    var menuKeyEquivalent: String {
        if let function = Self.functionKeys[keyCode], let scalar = UnicodeScalar(function) { return String(scalar) }
        return keyCharacter.lowercased()
    }

    private var keyCharacter: String {
        guard isValid else { return "?" }
        if Self.functionKeys[keyCode] != nil { return Self.keyNames[keyCode]! }
        guard let input = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(input, kTISPropertyUnicodeKeyLayoutData) else {
            return Self.keyNames[keyCode]!
        }
        let data = unsafeBitCast(property, to: CFData.self)
        guard let bytes = CFDataGetBytePtr(data) else { return Self.keyNames[keyCode]! }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 8)
        let result = UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
            UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState,
            characters.count, &length, &characters)
        guard result == noErr, length > 0 else { return Self.keyNames[keyCode]! }
        let value = String(utf16CodeUnits: characters, count: length)
        return value.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
            ? value : Self.keyNames[keyCode]!
    }

    private static let modifierPairs: [(UInt32, NSEvent.ModifierFlags)] = [
        (UInt32(controlKey), .control), (UInt32(optionKey), .option),
        (UInt32(shiftKey), .shift), (UInt32(cmdKey), .command)
    ]
    private static let keyNames: [UInt32: String] = [
        0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v", 11: "b",
        12: "q", 13: "w", 14: "e", 15: "r", 16: "y", 17: "t", 18: "1", 19: "2", 20: "3", 21: "4",
        22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "o",
        32: "u", 33: "[", 34: "i", 35: "p", 37: "l", 38: "j", 39: "'", 40: "k", 41: ";", 42: "\\",
        43: ",", 44: "/", 45: "n", 46: "m", 47: ".", 49: " ", 50: "`",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
        106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20", 123: "←", 124: "→", 125: "↓", 126: "↑"
    ]
    private static let functionKeys: [UInt32: UInt32] = {
        var result: [UInt32: UInt32] = [123: UInt32(NSLeftArrowFunctionKey), 124: UInt32(NSRightArrowFunctionKey),
            125: UInt32(NSDownArrowFunctionKey), 126: UInt32(NSUpArrowFunctionKey)]
        for (offset, code) in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90].enumerated() {
            result[UInt32(code)] = UInt32(NSF1FunctionKey + offset)
        }
        return result
    }()
}

/// Holds the working lease until a replacement has actually registered successfully.
final class HotKeyRegistration {
    static let signature: OSType = 0x4E564C31
    private(set) var shortcut: VeilShortcut?
    private(set) var eventID: UInt32 = 0
    private var reference: EventHotKeyRef?
    private var sequence: UInt32 = 0

    @discardableResult
    func replace(with candidate: VeilShortcut) -> OSStatus {
        guard candidate.isValid else { return OSStatus(paramErr) }
        if candidate == shortcut, reference != nil { return noErr }
        sequence &+= 1
        if sequence == 0 { sequence = 1 }
        var next: EventHotKeyRef?
        let result = RegisterEventHotKey(candidate.keyCode, candidate.modifiers,
            EventHotKeyID(signature: Self.signature, id: sequence), GetApplicationEventTarget(), 0, &next)
        guard result == noErr, let next else { return result == noErr ? OSStatus(paramErr) : result }
        let previous = reference
        reference = next; shortcut = candidate; eventID = sequence
        if let previous { UnregisterEventHotKey(previous) }
        return noErr
    }
    func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil; shortcut = nil; eventID = 0
    }
    deinit { unregister() }
}
