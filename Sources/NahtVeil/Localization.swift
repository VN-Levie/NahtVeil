import Foundation

enum IconStyle: String, CaseIterable {
    case moonN, portalN, cometN, tideN
    var title: String {
        switch self { case .moonN: return "Moon N"; case .portalN: return "Portal N"; case .cometN: return "Comet N"; case .tideN: return "Tide N" }
    }
}

enum AppLanguage: String, CaseIterable {
    case english = "en", vietnamese = "vi"
    var label: String { self == .english ? "English" : "Tiếng Việt" }
    func text(_ en: String, _ vi: String) -> String { self == .english ? en : vi }
    func themeName(_ theme: VeilTheme) -> String {
        if self == .english { return theme.title }
        switch theme {
        case .moonPond: return "Hồ cá đêm"
        case .rainCity: return "Thành phố mưa"
        case .fireflyForest: return "Rừng đom đóm"
        case .starVoyage: return "Du hành vũ trụ"
        case .meteorShower: return "Mưa sao băng"
        }
    }
    func themeDescription(_ theme: VeilTheme) -> String {
        if self == .english { return theme.subtitle }
        switch theme {
        case .moonPond: return "Cá koi, ánh trăng và những gợn nước."
        case .rainCity: return "Mưa rơi qua những ô cửa neon."
        case .fireflyForest: return "Đom đóm lấp lánh giữa khu rừng tĩnh lặng."
        case .starVoyage: return "Chuyến bay qua các hành tinh xa."
        case .meteorShower: return "Những vệt sáng lướt ngang bầu trời."
        }
    }
}
