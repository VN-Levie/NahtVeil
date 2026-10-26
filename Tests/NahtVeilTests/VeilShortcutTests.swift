import XCTest
import AppKit
import Carbon
@testable import NahtVeil

final class VeilShortcutTests: XCTestCase {
    func testShortcutValidationAndPersistence() throws {
        XCTAssertTrue(VeilShortcut.preferred.isValid)
        XCTAssertTrue(VeilShortcut.legacyDefault.isValid)
        XCTAssertFalse(VeilShortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(shiftKey)).isValid)
        XCTAssertFalse(VeilShortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: 0).isValid)
        XCTAssertFalse(VeilShortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(cmdKey) | 0x80000000).isValid)
        for code in [kVK_Escape, kVK_Tab, kVK_Return, kVK_Command, kVK_Control, kVK_Option, kVK_Shift] {
            XCTAssertFalse(VeilShortcut(keyCode: UInt32(code), modifiers: UInt32(cmdKey)).isValid)
        }
        XCTAssertFalse(VeilShortcut(keyCode: UInt32.max, modifiers: UInt32(cmdKey)).isValid)
        let data = try JSONEncoder().encode(VeilShortcut.preferred)
        XCTAssertEqual(try JSONDecoder().decode(VeilShortcut.self, from: data), .preferred)
        let invalid = Data("{\"keyCode\":-1,\"modifiers\":256}".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(VeilShortcut.self, from: invalid))
    }

    func testMatchingRequiresExactModifiersButIgnoresKeyboardMetadata() throws {
        func key(_ flags: NSEvent.ModifierFlags, code: UInt16 = UInt16(kVK_ANSI_C)) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: 0, context: nil, characters: "c", charactersIgnoringModifiers: "c",
                isARepeat: false, keyCode: code))
        }
        XCTAssertTrue(VeilShortcut.preferred.matches(try key([.command, .control])))
        XCTAssertTrue(VeilShortcut.preferred.matches(try key([.command, .control, .capsLock, .function, .numericPad])))
        XCTAssertFalse(VeilShortcut.preferred.matches(try key([.command, .control, .shift])))
        XCTAssertFalse(VeilShortcut.preferred.matches(try key([.command, .control, .option])))
        XCTAssertFalse(VeilShortcut.preferred.matches(try key([.command])))
        XCTAssertFalse(VeilShortcut.preferred.matches(try key([.command, .control], code: UInt16(kVK_ANSI_S))))
    }

    @MainActor
    func testConflictKeepsOriginalBindingAndSuccessfulReplacementReleasesIt() throws {
        _ = NSApplication.shared
        let modifiers = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        let original = VeilShortcut(keyCode: UInt32(kVK_F19), modifiers: modifiers)
        let occupied = VeilShortcut(keyCode: UInt32(kVK_F20), modifiers: modifiers)
        let first = HotKeyRegistration(), other = HotKeyRegistration(), probe = HotKeyRegistration()
        defer { first.unregister(); other.unregister(); probe.unregister() }
        guard first.replace(with: original) == noErr, other.replace(with: occupied) == noErr else {
            throw XCTSkip("Reserved test keys unavailable on this host")
        }
        let oldID = first.eventID
        XCTAssertNotEqual(first.replace(with: occupied), noErr)
        XCTAssertEqual(first.shortcut, original)
        XCTAssertEqual(first.eventID, oldID)
        XCTAssertNotEqual(probe.replace(with: original), noErr, "Original registration must survive a conflict")
        XCTAssertEqual(first.replace(with: original), noErr, "Same shortcut is a no-op")
        XCTAssertEqual(first.eventID, oldID)
        other.unregister()
        XCTAssertEqual(first.replace(with: occupied), noErr)
        XCTAssertEqual(first.shortcut, occupied)
        XCTAssertNotEqual(first.eventID, oldID)
        XCTAssertEqual(probe.replace(with: original), noErr, "Successful replacement releases old shortcut")
    }
}
