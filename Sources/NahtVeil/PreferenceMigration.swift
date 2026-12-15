import Foundation
import VeilCore

/// Run before AppKit creates the controller or Sparkle reads its preferences.
/// Read persistent domains only. Registered or global defaults are not user choices.
enum PreferenceMigration {
    static let previousID = "com.nahtsoft.NahtVeil"
    static let currentID = "vip.melab.nahtsoft.veil"
    private static let imported = "MeLabImportedV1"
    private static let validated = "NahtVeilValidatedPreferencesV1"

    static func prepareForLaunch() {
        guard Bundle.main.bundleIdentifier == currentID else { return }
        migrate(in: .standard, from: previousID, to: currentID)
    }

    static func migrate(in defaults: UserDefaults, from oldName: String, to newName: String) {
        var current = defaults.persistentDomain(forName: newName) ?? [:]
        guard boolean(current[validated]) != true else { return }
        // MeLab Setup already copied this domain. Do not resurrect settings
        // the user subsequently cleared, even if the old app is still present.
        let previous = boolean(current[imported]) == true ? [:] : defaults.persistentDomain(forName: oldName) ?? [:]
        let usingOldTouchMode = current["autoTouchID"] != nil && current["touchIDMode"] == nil
        for key in keys {
            if key == "touchIDMode" && usingOldTouchMode { continue }
            guard let value = current[key] ?? previous[key] else { continue }
            current[key] = checked(value, for: key)
        }
        current[imported] = true
        current[validated] = true
        defaults.setPersistentDomain(current, forName: newName)
    }

    private static let keys = [
        "theme", "brightness", "idleMinutes", "hideDock", "language", "requireAuthentication",
        "allowURLCommands", "allowNahtHub", "touchIDMode", "autoTouchID", "iconStyle",
        "showClock", "clockStyle", "use24Hour", "showSeconds", "showDate", "dateStyle",
        "showMessage", "customMessage", "infoAlignment", "infoVertical", "keyboardShortcut",
        "SUEnableAutomaticChecks"
    ]

    private static func boolean(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    private static func checked(_ value: Any, for key: String) -> Any? {
        switch key {
        case "requireAuthentication":
            // A damaged lock preference must not silently disable authentication.
            return boolean(value) ?? true
        case "allowURLCommands", "allowNahtHub", "SUEnableAutomaticChecks":
            return boolean(value) ?? false
        case "hideDock", "autoTouchID", "showClock", "use24Hour", "showSeconds", "showDate", "showMessage":
            return boolean(value)
        case "brightness", "idleMinutes", "infoVertical":
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
            let n = number.doubleValue
            guard n.isFinite else { return nil }
            if key == "idleMinutes" {
                guard (0...120).contains(n), n.rounded() == n else { return nil }
                return Int(n)
            }
            return ((key == "brightness" ? 0.15 : 0)...1).contains(n) ? n : nil
        case "keyboardShortcut":
            guard let data = value as? Data, data.count <= 4096,
                  let shortcut = try? JSONDecoder().decode(VeilShortcut.self, from: data),
                  shortcut.isValid else { return nil }
            return data
        default:
            guard let string = value as? String else { return nil }
            switch key {
            case "theme": return VeilTheme(rawValue: string)?.rawValue
            case "language": return AppLanguage(rawValue: string)?.rawValue
            case "touchIDMode": return TouchIDActivation(rawValue: string)?.rawValue
            case "iconStyle": return IconStyle(rawValue: string)?.rawValue
            case "clockStyle": return ClockStyle(rawValue: string)?.rawValue
            case "dateStyle": return DateDisplayStyle(rawValue: string)?.rawValue
            case "infoAlignment": return InfoAlignment(rawValue: string)?.rawValue
            case "customMessage": return String(string.prefix(InfoOverlayConfig.messageLimit))
            default: return nil
            }
        }
    }
}
