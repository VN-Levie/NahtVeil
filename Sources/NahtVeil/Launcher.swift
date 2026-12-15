import AppKit

@main
struct Launcher {
    static func main() {
        if let index = CommandLine.arguments.firstIndex(of: "--render-previews"), CommandLine.arguments.count > index + 1 {
            renderPreviews(at: URL(fileURLWithPath: CommandLine.arguments[index + 1])); return
        }
        PreferenceMigration.prepareForLaunch()
        let app = NSApplication.shared
        let controller = AppController()
        app.delegate = controller
        app.run()
    }
    private static func renderPreviews(at directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for theme in VeilTheme.allCases {
            let image = NSImage(size: NSSize(width: 960, height: 540))
            image.lockFocus()
            PixelSceneRenderer.draw(theme: theme, in: NSRect(x: 0, y: 0, width: 960, height: 540), time: 8.3, seed: 11, brightness: 0.85)
            image.unlockFocus()
            guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else { continue }
            try? png.write(to: directory.appendingPathComponent("\(theme.rawValue).png"))
        }
        // Clock/date/message samples at a fixed time so styles can be compared.
        var parts = DateComponents(); parts.year = 2026; parts.month = 11; parts.day = 6; parts.hour = 21; parts.minute = 47; parts.second = 32
        let sample = Calendar.current.date(from: parts) ?? Date()
        for style in ClockStyle.allCases {
            let info = InfoOverlayConfig(clockStyle: style, use24Hour: style != .minimal, showSeconds: style == .analog,
                dateStyle: style == .pixel ? .numeric : .full, showMessage: true,
                message: "Đang chạy tác vụ, vui lòng không chạm máy.", language: .vietnamese)
            let image = NSImage(size: NSSize(width: 1280, height: 720))
            image.lockFocus()
            let rect = NSRect(x: 0, y: 0, width: 1280, height: 720)
            PixelSceneRenderer.draw(theme: .moonPond, in: rect, time: 8.3, seed: 11, brightness: 0.65)
            InfoOverlayRenderer.draw(info, in: rect, date: sample, brightness: 0.65)
            image.unlockFocus()
            guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else { continue }
            try? png.write(to: directory.appendingPathComponent("clock-\(style.rawValue).png"))
        }
    }
}
