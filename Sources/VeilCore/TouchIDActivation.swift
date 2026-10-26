import Foundation

public enum TouchIDActivation: String, CaseIterable {
    case interaction, continuous, shortcutOnly
    public var armsOnShow: Bool { self == .continuous }
    public var armsOnCoverInteraction: Bool { self == .interaction }
}
