import AppKit

/// Render once for the virtual desktop. Core Animation presents the same images
/// on every display, with no Retina-sized bitmap copies in each window's draw().
struct SceneFrame {
    let artwork: CGImage
    let atmosphere: CGImage
}

final class SceneFrames {
    private struct Style: Equatable {
        let theme: VeilTheme
        let brightness: Double
        let world: CGSize
    }

    private final class Surface {
        let context: CGContext
        let graphics: NSGraphicsContext
        let bounds: CGRect

        init?(size: CGSize, limit: CGFloat) {
            let scale = min(1, limit / max(size.width, size.height))
            let width = max(1, Int(ceil(size.width * scale)))
            let height = max(1, Int(ceil(size.height * scale)))
            guard let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue |
                    CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
            context = bitmap
            graphics = NSGraphicsContext(cgContext: bitmap, flipped: false)
            bounds = CGRect(x: 0, y: 0, width: width, height: height)
        }

        func draw(_ style: Style, time: Double, pass: PixelSceneRenderer.Pass) -> CGImage? {
            let previous = NSGraphicsContext.current
            defer { NSGraphicsContext.current = previous }
            NSGraphicsContext.current = graphics
            context.clear(bounds)
            PixelSceneRenderer.draw(theme: style.theme, in: bounds, time: time, seed: 11,
                                    brightness: style.brightness, pass: pass)
            return context.makeImage()
        }
    }

    private var artwork: Surface?
    private var lighting: Surface?
    private var style: Style?
    private var lastFrame: SceneFrame?
    private var lastTime: TimeInterval?
    private var lightTime: TimeInterval?

    func reset() {
        artwork = nil
        lighting = nil
        style = nil
        lastFrame = nil
        lastTime = nil
        lightTime = nil
    }

    func frame(theme: VeilTheme, brightness: Double, world: CGSize, time: TimeInterval) -> SceneFrame? {
        guard world.width.isFinite, world.height.isFinite, world.width > 0, world.height > 0,
              time.isFinite, brightness.isFinite else { return nil }
        let requested = Style(theme: theme, brightness: brightness, world: world)
        if style?.world != world { reset() }
        if style == requested, lastTime == time { return lastFrame }
        // The tilted bands are a slow, 0.6–1.7% tint. Cache only the tint, not
        // the pixel art, camera motion, weather or particles beneath it.
        let refreshLight = style != requested || lightTime.map { time < $0 || time - $0 >= 0.5 } ?? true
        if artwork == nil { artwork = Surface(size: world, limit: 1920) }
        if lighting == nil { lighting = Surface(size: world, limit: 640) }
        guard let scene = artwork?.draw(requested, time: time, pass: .artwork) else { return lastFrame }
        let light = refreshLight ? lighting?.draw(requested, time: time, pass: .atmosphere) : lastFrame?.atmosphere
        guard let light else { return lastFrame }
        if refreshLight { lightTime = time }
        lastTime = time
        style = requested
        let result = SceneFrame(artwork: scene, atmosphere: light)
        lastFrame = result
        return result
    }
}
