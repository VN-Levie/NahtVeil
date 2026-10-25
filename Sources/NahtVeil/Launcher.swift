import AppKit

@main
struct Launcher {
    static func main() {
        if let index = CommandLine.arguments.firstIndex(of: "--render-previews"), CommandLine.arguments.count > index + 1 {
            renderPreviews(at: URL(fileURLWithPath: CommandLine.arguments[index + 1])); return
        }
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
    }
}
