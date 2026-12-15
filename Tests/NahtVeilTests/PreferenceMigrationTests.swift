import Foundation
import XCTest
@testable import NahtVeil

final class PreferenceMigrationTests: XCTestCase {
    private func fixture(old: [String: Any] = [:], current: [String: Any] = [:],
                         check: (UserDefaults, String, String) throws -> Void) throws {
        let prefix = "NahtVeilTests.\(UUID().uuidString)"
        let oldID = prefix + ".old", newID = prefix + ".new"
        let preferences = try XCTUnwrap(UserDefaults(suiteName: newID))
        defer {
            preferences.removePersistentDomain(forName: newID)
            preferences.removePersistentDomain(forName: oldID)
        }
        preferences.setPersistentDomain(old, forName: oldID)
        preferences.setPersistentDomain(current, forName: newID)
        PreferenceMigration.migrate(in: preferences, from: oldID, to: newID)
        try check(preferences, oldID, newID)
    }

    func testLegacyPreferencesVisibleBeforeControllerAndUpdaterUse() throws {
        let shortcut = try JSONEncoder().encode(VeilShortcut.preferred)
        let source: [String: Any] = [
            "theme": "moonPond", "brightness": 0.5, "idleMinutes": 15, "hideDock": true,
            "language": "vi", "requireAuthentication": true, "allowURLCommands": false,
            "allowNahtHub": true, "autoTouchID": false, "iconStyle": "moonN",
            "showClock": true, "clockStyle": "analog", "use24Hour": false, "showSeconds": true,
            "showDate": false, "dateStyle": "iso", "customMessage": "Xin chào", "showMessage": true,
            "infoAlignment": "left", "infoVertical": 0.2, "keyboardShortcut": shortcut,
            "SUEnableAutomaticChecks": false, "SUFeedURL": "ignore", "foreign": "ignore"
        ]
        try fixture(old: source) { d, oldID, newID in
            let migrated = try XCTUnwrap(d.persistentDomain(forName: newID))
            for (key, value) in source where !["SUFeedURL", "foreign"].contains(key) {
                XCTAssertTrue((value as? NSObject)?.isEqual(migrated[key]) == true, key)
            }
            XCTAssertTrue(d.bool(forKey: "requireAuthentication"))
            XCTAssertEqual(d.object(forKey: "SUEnableAutomaticChecks") as? Bool, false)
            XCTAssertEqual(d.data(forKey: "keyboardShortcut"), shortcut)
            XCTAssertNil(migrated["SUFeedURL"])
            XCTAssertNil(migrated["foreign"])
            XCTAssertTrue(NSDictionary(dictionary: source).isEqual(to: d.persistentDomain(forName: oldID)!))
        }
    }

    func testExistingMeLabValuesWinAndClearingSurvivesRelaunch() throws {
        let old: [String: Any] = ["requireAuthentication": false, "theme": "moonPond", "touchIDMode": "continuous",
                                   "SUEnableAutomaticChecks": true, "language": "vi", "allowURLCommands": true]
        let current: [String: Any] = ["requireAuthentication": true, "theme": "rainCity", "autoTouchID": false,
                                       "SUEnableAutomaticChecks": false, "allowURLCommands": false, "unrelated": 42]
        try fixture(old: old, current: current) { d, oldID, newID in
            XCTAssertTrue(d.bool(forKey: "requireAuthentication"))
            XCTAssertFalse(d.bool(forKey: "allowURLCommands"))
            XCTAssertFalse(d.bool(forKey: "SUEnableAutomaticChecks"))
            XCTAssertEqual(d.string(forKey: "theme"), "rainCity")
            XCTAssertEqual(d.string(forKey: "language"), "vi")
            XCTAssertEqual(d.integer(forKey: "unrelated"), 42)
            XCTAssertNil(d.object(forKey: "touchIDMode"))
            d.removeObject(forKey: "language")
            d.set(false, forKey: "requireAuthentication")
            let before = try XCTUnwrap(d.persistentDomain(forName: newID))
            PreferenceMigration.migrate(in: d, from: oldID, to: newID)
            XCTAssertTrue(NSDictionary(dictionary: before).isEqual(to: d.persistentDomain(forName: newID)!))
            XCTAssertNil(d.object(forKey: "language"))
        }
    }

    func testSetup111MarkerProtectsDeliberatelyClearedSettings() throws {
        let old: [String: Any] = ["requireAuthentication": true, "customMessage": "old",
                                   "keyboardShortcut": try JSONEncoder().encode(VeilShortcut.preferred),
                                   "SUEnableAutomaticChecks": true, "allowURLCommands": true]
        let current: [String: Any] = ["MeLabImportedV1": true, "requireAuthentication": false,
                                       "SUEnableAutomaticChecks": false, "touchIDMode": "shortcutOnly"]
        try fixture(old: old, current: current) { d, _, newID in
            let stored = try XCTUnwrap(d.persistentDomain(forName: newID))
            XCTAssertEqual(d.string(forKey: "touchIDMode"), "shortcutOnly")
            XCTAssertFalse(d.bool(forKey: "requireAuthentication"))
            XCTAssertFalse(d.bool(forKey: "SUEnableAutomaticChecks"))
            for key in ["customMessage", "keyboardShortcut", "allowURLCommands"] { XCTAssertNil(stored[key]) }
        }
    }

    func testFreshDomainsDoNotImportLaterUnrelatedData() throws {
        try fixture { d, oldID, newID in
            XCTAssertNil(d.object(forKey: "SUEnableAutomaticChecks"))
            XCTAssertNil(d.object(forKey: "requireAuthentication"))
            XCTAssertNil(d.object(forKey: "keyboardShortcut"))
            d.setPersistentDomain(["allowURLCommands": true], forName: oldID)
            PreferenceMigration.migrate(in: d, from: oldID, to: newID)
            XCTAssertNil(d.object(forKey: "allowURLCommands"))
        }
    }

    func testMalformedPreferencesFailClosedAndValidateTypes() throws {
        let malformed: [String: Any] = [
            "requireAuthentication": "false", "allowURLCommands": 1, "allowNahtHub": "yes",
            "SUEnableAutomaticChecks": "true", "theme": "bad", "brightness": true, "idleMinutes": 1.2,
            "infoVertical": -0.1, "dateStyle": 4, "customMessage": String(repeating: "a", count: 250),
            "keyboardShortcut": try JSONEncoder().encode(VeilShortcut(keyCode: 0, modifiers: 0))
        ]
        for imported in [true, false] {
            try fixture(old: malformed, current: imported ? malformed.merging(["MeLabImportedV1": true]) { $1 } : [:]) { d, _, newID in
                let stored = try XCTUnwrap(d.persistentDomain(forName: newID))
                XCTAssertTrue(d.bool(forKey: "requireAuthentication"))
                for key in ["allowURLCommands", "allowNahtHub", "SUEnableAutomaticChecks"] {
                    XCTAssertEqual(stored[key] as? Bool, false)
                }
                for key in ["brightness", "idleMinutes", "infoVertical", "dateStyle", "theme", "keyboardShortcut"] {
                    XCTAssertNil(stored[key], key)
                }
                XCTAssertEqual(d.string(forKey: "customMessage")?.count, InfoOverlayConfig.messageLimit)
            }
        }
    }
}
