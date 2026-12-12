import AppKit

enum VeilTheme: String, CaseIterable, Codable {
    case moonPond, rainCity, fireflyForest, starVoyage, meteorShower

    var title: String {
        switch self {
        case .moonPond: return "Moonlit Pond"
        case .rainCity: return "Midnight Rain"
        case .fireflyForest: return "Firefly Forest"
        case .starVoyage: return "Star Voyage"
        case .meteorShower: return "Meteor Shower"
        }
    }

    var subtitle: String {
        switch self {
        case .moonPond: return "Koi beneath a quiet moon"
        case .rainCity: return "Neon lights and passing rain"
        case .fireflyForest: return "A little light among the trees"
        case .starVoyage: return "A slow journey beyond the stars"
        case .meteorShower: return "Falling stars over a sleeping valley"
        }
    }
}

/// The 320 × 180 composition uses quarter-unit pixels: a 1280 × 720 art grid.
/// Curves, surface details, gradients, and diagonal strokes use that finer grid.
/// No timers, random generators, cached images, or mutable state live here.
enum PixelSceneRenderer {
    enum Pass { case complete, artwork, atmosphere }

    static func draw(theme: VeilTheme, in bounds: NSRect, time: Double, seed: Double, brightness: Double,
                     pass: Pass = .complete) {
        guard bounds.width > 0, bounds.height > 0,
              let graphics = NSGraphicsContext.current else { return }
        let context = graphics.cgContext
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: bounds)
        context.setShouldAntialias(false)
        context.interpolationQuality = .none

        // Normalize AppKit's two possible coordinate systems to a top-left origin.
        if graphics.isFlipped {
            context.translateBy(x: bounds.minX, y: bounds.minY)
        } else {
            context.translateBy(x: bounds.minX, y: bounds.maxY)
            context.scaleBy(x: 1, y: -1)
        }
        let scale = max(bounds.width / 320, bounds.height / 180)
        context.translateBy(x: (bounds.width - 320 * scale) / 2,
                            y: (bounds.height - 180 * scale) / 2)
        context.scaleBy(x: scale, y: scale)

        let t = time.isFinite ? time : 0
        let s = seed.isFinite ? seed : 0
        // Six percent overscan covers the full slow camera excursion. Every host
        // sees the same camera because it depends only on the shared world clock.
        let cameraX = sin(t * 0.021 + s) * 4 + sin(t * 0.009 + s * 0.7) * 2
        let cameraY = cos(t * 0.017 + s * 0.5) * 2.5 + sin(t * 0.011) * 1
        context.translateBy(x: 160, y: 90)
        context.scaleBy(x: 1.06, y: 1.06)
        context.translateBy(x: -160 + cameraX, y: -90 + cameraY)
        let canvas = Canvas(context: context,
                            brightness: brightness.isFinite ? brightness : 0.6,
                            time: t, seed: s)
        if pass == .atmosphere {
            canvas.atmosphere(theme: theme)
            return
        }
        switch theme {
        case .moonPond: moonPond(canvas, t, s)
        case .rainCity: rainCity(canvas, t, s)
        case .fireflyForest: fireflyForest(canvas, t, s)
        case .starVoyage: starVoyage(canvas, t, s)
        case .meteorShower: meteorShower(canvas, t, s)
        }
        if pass == .complete { canvas.atmosphere(theme: theme) }
    }

    private struct Canvas {
        let context: CGContext
        let level: Double
        let time: Double
        let seed: Double
        let redLight: Double
        let greenLight: Double
        let blueLight: Double

        init(context: CGContext, brightness: Double, time: Double, seed: Double) {
            self.context = context
            self.time = time
            self.seed = seed
            level = pow(max(0, min(1, brightness)), 0.8)
            let ambient = 0.975 + sin(time * 0.027 + seed) * 0.025
            redLight = ambient * (0.992 + sin(time * 0.017 + seed) * 0.008)
            greenLight = ambient * (0.995 + sin(time * 0.019 + seed + 1) * 0.005)
            blueLight = ambient * (0.992 + cos(time * 0.023 + seed) * 0.008)
        }

        private func snap(_ value: Double) -> Double { floor(value * 4) / 4 }

        func color(_ hex: UInt32, _ alpha: Double = 1) {
            context.setFillColor(red: Double((hex >> 16) & 255) / 255 * level * redLight,
                                 green: Double((hex >> 8) & 255) / 255 * level * greenLight,
                                 blue: Double(hex & 255) / 255 * level * blueLight,
                                 alpha: max(0, min(1, alpha)))
        }

        func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ hex: UInt32, _ alpha: Double = 1) {
            color(hex, alpha)
            context.fill(CGRect(x: snap(x), y: snap(y), width: max(0.25, snap(w)), height: max(0.25, snap(h))))
        }

        func oval(_ x: Double, _ y: Double, _ rx: Int, _ ry: Int, _ hex: UInt32, _ alpha: Double = 1) {
            guard rx > 0, ry > 0 else { return }
            color(hex, alpha)
            for row in (-ry * 4)...(ry * 4) {
                let ratio = Double(row) / Double(ry * 4 + 1)
                let halfWidth = snap(Double(rx) * sqrt(max(0, 1 - ratio * ratio)))
                context.fill(CGRect(x: snap(x) - halfWidth, y: snap(y) + Double(row) / 4,
                                    width: halfWidth * 2 + 0.25, height: 0.25))
            }
        }

        /// A stepped raster stroke with one art pixel as its smallest unit.
        func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double,
                  _ hex: UInt32, _ alpha: Double = 1, width: Double = 0.25) {
            let steps = max(1, Int(ceil(max(abs(x2 - x1), abs(y2 - y1)) * 4)))
            color(hex, alpha)
            let size = max(0.25, snap(width))
            for i in 0...steps {
                let fraction = Double(i) / Double(steps)
                context.fill(CGRect(x: snap(x1 + (x2 - x1) * fraction),
                                    y: snap(y1 + (y2 - y1) * fraction), width: size, height: size))
            }
        }

        func glow(_ x: Double, _ y: Double, _ hex: UInt32, _ strength: Double = 1) {
            oval(x, y, 3, 3, hex, 0.025 * strength)
            oval(x, y, 2, 2, hex, 0.045 * strength)
            rect(x - 0.5, y - 0.5, 1.25, 1.25, hex, 0.18 * strength)
            rect(x, y, 0.5, 0.5, hex, strength)
        }

        func sky(_ colors: [UInt32]) {
            gradient(0, 0, 320, 180, colors)
        }

        func gradient(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ colors: [UInt32]) {
            guard !colors.isEmpty else { return }
            let rows = max(2, Int(ceil(height * 2)))
            for row in 0..<rows {
                let position = Double(row) / Double(rows - 1) * Double(colors.count - 1)
                let index = Int(position)
                let fraction = position - Double(index)
                let a = colors[index], b = colors[min(index + 1, colors.count - 1)]
                var mixed: UInt32 = 0
                for shift in [16, 8, 0] {
                    let channel = Double((a >> shift) & 255) * (1 - fraction)
                        + Double((b >> shift) & 255) * fraction
                    mixed |= UInt32(channel.rounded()) << shift
                }
                rect(x, y + Double(row) / 2, width, 0.5, mixed)
            }
        }

        func atmosphere(theme: VeilTheme) {
            let tint: UInt32
            switch theme {
            case .moonPond: tint = 0x93B9B2
            case .rainCity: tint = 0x9D9BC5
            case .fireflyForest: tint = 0x9CBE91
            case .starVoyage: tint = 0x9997C4
            case .meteorShower: tint = 0xB3A5C9
            }
            // The entire image receives a very faint, slowly traveling light veil.
            // The lighting and camera move continuously; no per-frame randomness.
            context.saveGState()
            context.translateBy(x: 160, y: 90)
            context.rotate(by: -0.14)
            for row in 0..<112 {
                let y = Double(row) * 2 - 112
                let wave = 0.5 + 0.5 * sin(y * 0.035 - time * 0.035 + seed)
                rect(-190, y, 380, 2, tint, 0.006 + wave * 0.011)
            }
            context.restoreGState()
        }
    }

    private static func noise(_ value: Double) -> Double {
        let raw = sin(value * 127.1 + 311.7) * 43758.5453123
        return raw - floor(raw)
    }

    private static func wrap(_ value: Double, _ length: Double) -> Double {
        value - floor(value / length) * length
    }

    private static func moonPond(_ p: Canvas, _ t: Double, _ seed: Double) {
        p.sky([0x11182E, 0x17213A, 0x202C43, 0x263D50, 0x294C5A, 0x264955])
        for i in 0..<79 {
            let n = Double(i) + seed * 31
            let x = noise(n) * 320
            let y = noise(n + 109) * 66
            p.rect(x, y, i % 7 == 0 ? 0.5 : 0.25, 0.25, 0xB1C5D8, 0.25 + 0.3 * (0.5 + 0.5 * sin(t * 0.45 + n)))
        }

        // A broad stepped halo and a warm, imperfect moon.
        let moonX = 234.0 + sin(t * 0.012 + seed) * 2
        p.oval(moonX, 30, 23, 23, 0x7B9AA6, 0.035)
        p.oval(moonX, 30, 18, 18, 0xA8C0B8, 0.05)
        p.oval(moonX, 30, 12, 12, 0xDBDDB3)
        p.oval(moonX - 2, 28, 10, 10, 0xEEEAC5)
        p.rect(moonX + 3, 24, 4, 2, 0xD2D4AD)
        p.rect(moonX + 5, 29, 3, 3, 0xC6CDA8)
        p.rect(moonX - 6, 34, 5, 2, 0xD5D7AF)
        for i in 0..<14 {
            let n = Double(i)
            let x = moonX - 7 + noise(n + 3) * 13
            let y = 22 + noise(n + 17) * 15
            p.oval(x, y, i % 3 == 0 ? 2 : 1, 1, 0xC8CDA9, 0.25)
            p.rect(x - 0.5, y - 0.75, 1, 0.25, 0xF4EFCF, 0.55)
        }

        // Distant mountains and their tree line, intentionally quieter than the pond.
        for i in 0..<640 {
            let x = Double(i) / 2
            let n = x / 8
            let top = 49 + sin(n * 0.24) * 6 + sin(n * 0.63) * 3 + sin(n * 2.9) * 0.6
            p.rect(x, top, 0.5, 70 - top, 0x29384B)
            p.rect(x, top, 0.5, 0.5, 0x4C5B6B, 0.35)
            let nearTop = 61 + sin(n * 0.36 + 1.4) * 4 + sin(n * 5.1) * 0.45
            p.rect(x, nearTop, 0.5, 73 - nearTop, 0x1B3443)
        }
        p.gradient(0, 68, 320, 112, [0x244957, 0x244A57, 0x214551, 0x1D3F49, 0x19373F])
        p.rect(0, 70, 320, 2, 0x335761)

        // Moon reflection breaks into narrow drifting ribbons.
        for i in 0..<21 {
            let row = Double(i)
            let y = 74 + row * 4
            let width = 4 + row * 0.65 + noise(row + seed + 11) * 9
            let x = moonX - width / 2 + sin(t * 0.53 + row * 1.8) * (1 + row * 0.12)
            p.rect(x, y, width, i % 3 == 0 ? 2 : 1, i % 3 == 0 ? 0xA8B8A0 : 0x708F8B, 0.48 - row * 0.011)
        }
        for i in 0..<153 {
            let n = Double(i) + seed * 17
            let x = wrap(noise(n) * 338 + t * (0.3 + noise(n + 4) * 0.3), 338) - 9
            let y = 75 + noise(n + 79) * 103
            p.rect(x, y, 2 + noise(n + 12) * 9, 0.25, i % 3 == 0 ? 0x527A7C : 0x35616A, 0.5)
            if i % 5 == 0 { p.rect(x + 2, y + 0.75, 2, 0.25, 0x70918C, 0.24) }
        }

        // These routes cover the shared world, so a fish crosses a display seam
        // naturally when every screen renders the same time, seed, and union bounds.
        koi(p, x: wrap(105 + t * 3.5 + seed * 29, 356) - 18,
            y: 106 + sin(t * 0.049 + seed) * 29,
            facing: 1, phase: t * 1.5, gold: false)
        koi(p, x: 338 - wrap(116 + t * 2.8 + seed * 17, 356),
            y: 119 + sin(t * 0.043 + seed + 2) * 35,
            facing: -1, phase: t * 1.2 + 2, gold: true)
        koi(p, x: wrap(220 + t * 2.2 + seed * 37, 356) - 18,
            y: 87 + sin(t * 0.061 + seed + 1) * 12,
            facing: 1, phase: t * 1.35 + 4, gold: false)

        lily(p, 45, 124, flower: true)
        lily(p, 69, 135, flower: false)
        lily(p, 92, 159, flower: true)
        lily(p, 268, 111, flower: false)
        lily(p, 282, 118, flower: true)

        // Foreground stones and reeds anchor the water to the frame.
        p.oval(296, 173, 24, 10, 0x142C33)
        p.oval(311, 164, 12, 7, 0x3B5051)
        p.rect(305, 158, 11, 2, 0x62706A)
        p.oval(284, 176, 12, 6, 0x2B4445)
        for i in 0..<13 {
            let x = Double(i) * 3 - 3
            let height = 12 + noise(Double(i) + seed) * 21
            let sway = sin(t * 0.2 + Double(i)) * 0.75
            p.line(x, 180, x + sway, 180 - height, i % 2 == 0 ? 0x315C51 : 0x214A42, 1, width: 0.75)
            p.line(x, 177, x + (i % 2 == 0 ? 3 : -3) + sway, 180 - height + 5, 0x3E6857, 1, width: 0.5)
            if i % 3 == 0 { p.rect(x + sway - 0.25, 177 - height, 1, 4, 0x9A8860) }
        }

        // Overhanging willow: broken, soft-edged clusters rather than a solid frame.
        p.line(-2, 13, 29, 19, 0x152C33, 1, width: 1.75)
        p.line(29, 19, 56, 24, 0x152C33, 1, width: 1)
        p.line(14, 16, 34, 11, 0x152C33, 1, width: 0.75)
        for i in 0..<19 {
            let n = Double(i)
            let x = n * 2.9 - 2
            let start = 15 + x * 0.16 + noise(n + 25) * 2
            let length = 10 + noise(n + 40) * 26
            let sway = sin(t * 0.21 + n * 0.31) * 1.25
            for j in 0..<Int(length / 1.75) {
                let dy = Double(j) * 1.75
                let curve = sin(dy / length * 1.5) * (2 + sway)
                let px = x + curve
                p.line(px, start + dy, px + 0.25, start + dy + 1.75, 0x42634B, 0.55)
                p.line(px, start + dy, px + (j % 2 == 0 ? 0.75 : -0.75), start + dy + 1.5,
                       i % 2 == 0 ? 0x487153 : 0x315847, 0.9, width: 0.5)
            }
        }
        for i in 0..<12 {
            let n = Double(i) + seed * 9
            let x = noise(n + 20) * 300 + 10 + sin(t * 0.35 + n) * 4
            let y = 88 + noise(n + 80) * 70 + cos(t * 0.42 + n) * 3
            let pulse = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(t * 0.7 + n * 1.7), 2)
            p.glow(x, y, 0xCED58C, pulse)
        }
    }

    private static func koi(_ p: Canvas, x: Double, y: Double, facing: Double, phase: Double, gold: Bool) {
        func part(_ dx: Double, _ dy: Double, _ w: Double, _ h: Double, _ color: UInt32, _ alpha: Double = 1) {
            p.rect(x + (facing > 0 ? dx : -dx - w), y + dy, w, h, color, alpha)
        }
        p.oval(x, y + 4, 10, 2, 0x102D38, 0.45)
        let tailY = sin(phase) * 1.4
        for ray in 0..<9 {
            let ry = Double(ray) * 0.5 - 2
            p.line(x - facing * 5, y, x - facing * (10.5 - abs(ry) * 0.45), y + tailY + ry,
                   gold ? 0xCBB47D : 0xD3C2A5, 0.65, width: 0.5)
        }
        for side in [-1.0, 1.0] {
            for ray in 0..<5 {
                let n = Double(ray)
                p.line(x - facing, y + side, x - facing * (2.5 + n * 0.55), y + side * (3.25 + sin(phase + side) * 0.35),
                       gold ? 0xAAAC82 : 0xB9C8B8, 0.48)
            }
        }
        p.oval(x, y, 6, 2, gold ? 0xD0B579 : 0xDBCCB2)
        p.oval(x + facing * 4, y, 2, 1, gold ? 0xDDC38A : 0xE5D6BC)
        part(-3.5, -1.5, 2.5, 1.25, gold ? 0xC88D50 : 0xBE7060)
        part(-2, -1.75, 2.25, 2.25, gold ? 0xC88D50 : 0xBE7060)
        part(2.75, -0.5, 2, 1.5, gold ? 0xBC8846 : 0xB36858)
        part(4.25, -0.25, 1.25, 1, gold ? 0xBC8846 : 0xB36858)
        for column in 0..<10 {
            let dx = Double(column) * 0.75 - 4
            for row in 0..<3 {
                let dy = Double(row) * 0.75 - 0.75
                part(dx + Double(row % 2) * 0.25, dy, 0.25, 0.5, gold ? 0xF0D7A0 : 0xF2E8D3, 0.42)
                part(dx + 0.25, dy + 0.25, 0.25, 0.25, 0x6C8680, 0.3)
            }
        }
        part(-2, -1.25, 5, 0.25, 0xF0E3C2, 0.65)
        part(5, -0.75, 0.5, 0.5, 0x233E43)
        part(5.25, -0.75, 0.25, 0.25, 0xE5DBBC)
        p.rect(x - 11, y + 5.5, 13, 0.25, 0x568080, 0.32)
    }

    private static func lily(_ p: Canvas, _ x: Double, _ y: Double, flower: Bool) {
        p.oval(x, y + 2, 10, 4, 0x153A3E, 0.65)
        p.oval(x, y, 9, 3, 0x3F6B58)
        p.rect(x - 5, y - 2, 9, 1, 0x66876A)
        p.rect(x + 1, y, 8, 1, 0x254C46)
        p.rect(x + 4, y + 1, 5, 1, 0x254C46)
        for i in 0..<5 {
            let angle = Double(i) * 0.8 + 2
            p.line(x, y, x + cos(angle) * 7, y + sin(angle) * 2, 0x82A17B, 0.38)
        }
        if flower {
            p.oval(x, y - 5, 1, 3, 0xC492A4)
            p.oval(x - 2, y - 3, 2, 1, 0xA56F91)
            p.oval(x + 2, y - 3, 2, 1, 0xC08CA6)
            p.oval(x, y - 3, 2, 1, 0xDEC2BF)
            p.line(x - 0.25, y - 6, x - 0.25, y - 3, 0xEDD1CD, 0.7)
            p.rect(x - 0.75, y - 2.5, 1.5, 0.5, 0xE5CD8D)
        }
    }

    private static func rainCity(_ p: Canvas, _ t: Double, _ seed: Double) {
        p.sky([0x15172C, 0x1C2039, 0x272944, 0x34314D, 0x293544, 0x1C2938])
        for i in 0..<8 {
            let n = Double(i)
            let x = wrap(n * 53 + t * 0.45 + seed * 19, 390) - 65
            p.rect(x, 13 + noise(n + 13) * 28, 39 + noise(n + 5) * 36, 3, 0x50516A, 0.16)
        }
        for i in 0..<17 {
            let n = Double(i)
            let x = n * 20 - 5
            let h = 28 + noise(n + seed + 17) * 43
            p.rect(x, 123 - h, 15 + noise(n + 5) * 8, h, 0x30384E)
            if i % 3 == 0 { p.rect(x + 7, 114 - h, 1, 10, 0x465267) }
            for j in 0..<6 {
                if noise(n * 8 + Double(j)) > 0.4 {
                    p.rect(x + 4, 128 - h + Double(j) * 6, 2, 2, 0x73817E, 0.28)
                }
            }
        }

        building(p, x: -8, y: 48, width: 43, bottom: 143, seed: seed + 1, face: 0x1B283B, light: 0x81ACA5, t: t)
        building(p, x: 42, y: 28, width: 42, bottom: 139, seed: seed + 2, face: 0x252B42, light: 0xCCAD85, t: t)
        p.rect(47, 25, 31, 3, 0x46556B)
        p.rect(64, 14, 1, 12, 0x657087)
        p.glow(64, 14, 0xD18688, 0.55 + 0.2 * sin(t))
        building(p, x: 90, y: 69, width: 39, bottom: 143, seed: seed + 3, face: 0x202C40, light: 0x6AA3AA, t: t)
        building(p, x: 147, y: 48, width: 40, bottom: 140, seed: seed + 4, face: 0x1E283D, light: 0xB39D95, t: t)
        p.rect(148, 46, 38, 2, 0x566079)
        building(p, x: 195, y: 23, width: 43, bottom: 143, seed: seed + 5, face: 0x26283E, light: 0xBA8DA5, t: t)
        p.rect(200, 20, 33, 3, 0x424561)
        building(p, x: 250, y: 56, width: 43, bottom: 144, seed: seed + 6, face: 0x232F42, light: 0x80ADAF, t: t)
        building(p, x: 300, y: 35, width: 36, bottom: 144, seed: seed + 7, face: 0x1C2939, light: 0xB6A582, t: t)

        // Street-level shop fronts and graphic neon signs, with no text.
        p.rect(10, 113, 72, 31, 0x172534)
        p.rect(15, 121, 25, 20, 0x386A70)
        p.rect(18, 124, 19, 14, 0x628A83)
        p.rect(44, 120, 32, 21, 0x3D5364)
        p.rect(59, 120, 2, 21, 0x1C303D)
        p.rect(10, 111, 72, 4, 0x63B8B6)
        p.rect(7, 115, 78, 3, 0x284653)
        p.rect(12, 108, 68, 2, 0x519EAD, 0.3)
        p.rect(203, 119, 83, 25, 0x172332)
        p.rect(208, 123, 29, 18, 0x6A4C6A)
        p.rect(241, 123, 40, 18, 0x47465E)
        p.rect(256, 123, 2, 18, 0x202D3D)
        p.rect(201, 115, 87, 4, 0xBF719D)
        p.rect(205, 111, 79, 2, 0x673D65, 0.65)
        p.rect(238, 69, 18, 34, 0x46314E)
        p.rect(240, 71, 14, 30, 0xB66C9C)
        p.rect(242, 73, 10, 26, 0x2C2C47)
        p.rect(246, 77, 2, 6, 0xD79BC0)
        p.rect(244, 82, 6, 2, 0xD79BC0)
        p.rect(246, 84, 2, 6, 0xD79BC0)
        p.rect(244, 93, 6, 2, 0x9E83BB)
        p.rect(241, 103, 11, 2, 0x835170)
        // Fine shop glazing, tiled awnings, and roof wires read at display size.
        for i in 0..<18 {
            let x = 11 + Double(i) * 4
            p.rect(x, 111, 0.25, 4, 0xC1D3CB, 0.3)
            p.rect(202 + Double(i) * 4.5, 115, 0.25, 3.5, 0xE4AAC8, 0.3)
        }
        for i in 0..<9 {
            p.rect(17 + Double(i) * 2.25, 134, 0.75, 3.5, 0x9EBC9F, 0.55)
            p.rect(210 + Double(i) * 2.75, 136, 1.25, 1, 0xC295A7, 0.5)
        }
        p.line(83, 49, 145, 56, 0x83909D, 0.36)
        p.line(84, 49.5, 145, 56.5, 0x142338, 0.6)
        p.rect(16, 122, 0.25, 17, 0xBDD5CE, 0.5)
        p.rect(45, 121, 29, 0.25, 0xB3C1CB, 0.4)
        p.rect(210, 124, 25, 0.25, 0xD7ADBF, 0.4)

        p.rect(0, 143, 320, 37, 0x182937)
        p.rect(0, 143, 320, 2, 0x4B5361)
        p.rect(0, 148, 320, 1, 0x304354)
        for i in 0..<34 {
            let n = Double(i)
            let y = 148 + noise(n + seed + 40) * 33
            let sourceX = i % 2 == 0 ? 42.0 : 247.0
            let width = 4 + noise(n + 3) * 33
            p.rect(sourceX - width / 2 + sin(n * 2 + t * 0.8) * 10, y, width, 1,
                   i % 2 == 0 ? 0x579A9F : 0x9F6187, 0.3 + noise(n) * 0.3)
        }
        for i in 0..<20 {
            let n = Double(i) + seed * 4
            let phase = wrap(t * 0.65 + noise(n + 20) * 3, 3)
            let x = noise(n) * 320
            let y = 151 + noise(n + 7) * 29
            let radius = 1 + floor(phase * 2)
            p.rect(x - radius, y, radius * 2, 1, 0x738898, 0.22 * (1 - phase / 3))
            if phase < 0.35 { p.rect(x, y - 2, 1, 2, 0x97A6B1, 0.35) }
        }

        // A street lamp and a small moving umbrella bring scale to the city.
        p.rect(133, 93, 2, 52, 0x6A7882)
        p.rect(133, 92, 13, 2, 0x73828B)
        p.rect(141, 94, 7, 2, 0xD7C394)
        p.oval(144, 104, 11, 10, 0xC4AE7E, 0.045)
        p.glow(144, 96, 0xE2C997, 0.8)
        let pedestrianX = 103 + sin(t * 0.022 + seed) * 19
        p.rect(pedestrianX, 135, 3, 9, 0x101F2C)
        p.rect(pedestrianX - 1, 143, 2, 3, 0x111E2A)
        p.rect(pedestrianX + 3, 143, 2, 3, 0x111E2A)
        p.rect(pedestrianX + 1, 128, 1, 8, 0x7A8790)
        p.rect(pedestrianX - 6, 127, 15, 2, 0x73839B)
        p.rect(pedestrianX - 4, 125, 11, 2, 0x8791A7)
        p.rect(pedestrianX - 1, 124, 5, 1, 0xA2A6B5)

        for i in 0..<168 {
            let n = Double(i) + seed * 13
            let speed = 29 + noise(n + 12) * 30
            let y = wrap(noise(n + 8) * 205 + t * speed, 205) - 12
            let x = wrap(noise(n) * 340 + t * speed * 0.14, 340) - 10
            let length = i % 3 == 0 ? 5.0 : 3.0
            let alpha = i % 3 == 0 ? 0.28 : 0.14
            p.line(x, y, x + length * 0.16, y + length, 0xA1BACB, alpha, width: i % 3 == 0 ? 0.5 : 0.25)
        }
    }

    private static func building(_ p: Canvas, x: Double, y: Double, width: Double, bottom: Double,
                                 seed: Double, face: UInt32, light: UInt32, t: Double) {
        p.rect(x, y, width, bottom - y, face)
        p.rect(x, y, width, 2, 0x485169, 0.7)
        p.rect(x + width - 5, y + 2, 5, bottom - y - 2, 0x101F31, 0.4)
        p.rect(x + 0.75, y + 2, 0.25, bottom - y - 2, 0x708397, 0.28)
        p.rect(x + 1, y + 0.5, width - 2, 0.25, 0x9CA6B3, 0.4)
        // Subtle floor ledges, cladding seams and roof ventilation.
        for level in 0..<Int((bottom - y - 6) / 9) {
            let rowY = y + 5 + Double(level) * 9
            p.rect(x + 1, rowY, width - 7, 0.25, 0x617185, 0.23)
            p.rect(x + 2, rowY + 0.5, width - 8, 0.25, 0x101C2C, 0.3)
        }
        p.rect(x + width - 13, y - 2.5, 7, 2.5, 0x465167)
        for grille in 0..<6 { p.rect(x + width - 12.5 + Double(grille), y - 2, 0.25, 1.5, 0x8893A2, 0.5) }
        let columns = max(1, Int((width - 8) / 8))
        let rows = max(1, Int((bottom - y - 9) / 9))
        for row in 0..<rows {
            for col in 0..<columns {
                let n = Double(row * 7 + col) + seed * 37
                let lit = noise(n) > 0.43
                let pulse = 0.88 + 0.12 * sin(t * 0.09 + n)
                p.rect(x + 5 + Double(col) * 8, y + 7 + Double(row) * 9, 3, 4,
                       lit ? light : 0x334256, lit ? (0.4 + noise(n + 4) * 0.5) * pulse : 0.6)
                if lit && row % 3 == 0 {
                    p.rect(x + 5 + Double(col) * 8, y + 9 + Double(row) * 9, 3, 1, face, 0.6)
                }
                let wx = x + 5 + Double(col) * 8
                let wy = y + 7 + Double(row) * 9
                p.rect(wx - 0.25, wy - 0.25, 3.5, 0.25, 0x80909D, 0.3)
                p.rect(wx + 1.25, wy, 0.25, 4, face, 0.7)
                if lit {
                    p.rect(wx, wy + 3.5, 3, 0.25, light, 0.45)
                    p.rect(wx + 0.5, wy + 2.25, 0.75, 0.5, face, 0.7)
                }
            }
        }
    }

    private static func fireflyForest(_ p: Canvas, _ t: Double, _ seed: Double) {
        p.sky([0x101E29, 0x162E38, 0x1E4148, 0x2B5353, 0x274C45, 0x1C3933])
        p.oval(203, 45, 21, 21, 0x91B8A4, 0.055)
        p.oval(203, 45, 10, 10, 0xB5C9AA, 0.56)
        p.oval(207, 42, 10, 10, 0x1C3942)

        // Successively darker trunks give a readable clearing at the center.
        for i in 0..<19 {
            let n = Double(i)
            let x = n * 19 + noise(n + seed) * 7 - 9
            let top = 25 + noise(n + 40) * 24
            p.rect(x, top, 3 + noise(n + 8) * 4, 105 - top, 0x345651, 0.65)
            p.rect(x - 5, top + 15, 7, 2, 0x345651, 0.6)
            p.rect(x + 3, top + 27, 7, 2, 0x345651, 0.6)
        }
        for i in 0..<10 {
            let n = Double(i)
            let x = n * 35 - 8
            p.rect(x, 29 + noise(n) * 15, 7, 91, 0x26453F)
            p.rect(x + 6, 49, 13, 3, 0x26453F)
            p.rect(x + 16, 40, 3, 12, 0x26453F)
            p.oval(x + 4, 28, 25, 16, 0x254A43)
            p.oval(x + 13, 39, 18, 9, 0x2B5147)
        }
        p.rect(0, 107, 320, 73, 0x1E3A31)
        for i in 0..<28 {
            let n = Double(i)
            p.oval(n * 12 - 3, 110 + noise(n + seed) * 8, 12, 5, 0x2C4B37)
        }

        // A winding path is made from shallow horizontal terraces.
        for row in 0..<284 {
            let y = 109 + Double(row) / 4
            let depth = (y - 109) / 70
            let center = 162 + sin(depth * 5.3) * 15 - depth * 14
            let halfWidth = 2 + depth * depth * 28
            p.rect(center - halfWidth, y, halfWidth * 2, 0.25, row % 23 == 0 ? 0x52604A : 0x465440)
            p.rect(center - halfWidth - 2, y, 2, 0.25, 0x3A5039)
            p.rect(center + halfWidth, y, 2, 0.25, 0x2F4833)
            if row % 37 == 0 { p.rect(center - 3, y, 5, 0.25, 0x6F7553, 0.6) }
        }
        for i in 0..<67 {
            let n = Double(i) + seed * 13
            let x = noise(n) * 320
            let y = 115 + noise(n + 42) * 65
            if x < 111 || x > 185 {
                p.rect(x, y, 2 + noise(n + 10) * 4, 1, i % 2 == 0 ? 0x50734C : 0x33553B, 0.7)
                if i % 4 == 0 { p.rect(x + 1, y - 2, 1, 2, 0x587850, 0.6) }
            }
        }

        // Thin horizontal mist bands sit between the far wood and foreground.
        for i in 0..<7 {
            let n = Double(i)
            let x = 74 + sin(t * 0.055 + n * 1.8) * 22 + n * 13
            p.rect(x, 94 + n * 5, 44 + noise(n) * 47, 1 + Double(i % 2), 0xA3B8A2, 0.045)
        }

        // Two asymmetrical old trees frame the clearing without hiding the scene.
        p.rect(29, 17, 13, 137, 0x172D2A)
        p.rect(40, 54, 5, 93, 0x263B2E)
        p.rect(31, 48, 2, 68, 0x3C4936)
        p.rect(24, 132, 23, 17, 0x172D2A)
        p.rect(17, 147, 37, 4, 0x172D2A)
        p.rect(39, 46, 26, 5, 0x172D2A)
        p.rect(61, 35, 5, 15, 0x172D2A)
        p.rect(9, 33, 24, 5, 0x172D2A)
        p.rect(8, 21, 5, 15, 0x172D2A)
        p.rect(274, 11, 16, 150, 0x142C29)
        p.rect(270, 65, 5, 89, 0x243A2C)
        p.rect(281, 49, 2, 77, 0x384731)
        p.rect(261, 153, 37, 6, 0x142C29)
        p.rect(249, 48, 28, 6, 0x142C29)
        p.rect(245, 34, 6, 20, 0x142C29)
        p.rect(288, 69, 24, 5, 0x142C29)
        for i in 0..<13 {
            let n = Double(i)
            let x = n * 29 - 12
            let y = 5 + sin(n * 0.9) * 9
            p.oval(x, y, 29, 21, 0x152F2C)
            p.oval(x + 10, y + 14, 19, 10, i % 2 == 0 ? 0x234333 : 0x1C3B31)
            p.rect(x + 4, y + 21, 8, 2, 0x35583D, 0.7)
        }

        // Quarter-pixel bark, thin twigs, and leaf pairs soften the large masses.
        for i in 0..<57 {
            let n = Double(i)
            let left = i % 2 == 0
            let x = (left ? 30.0 : 275.0) + noise(n + 11) * 10
            let y = 43 + noise(n + 70) * 108
            p.line(x, y, x + sin(n) * 0.5, y + 1 + noise(n + 40) * 8,
                   i % 3 == 0 ? 0x687056 : 0x0B2526, 0.3)
        }
        for i in 0..<178 {
            let n = Double(i) + seed
            let x = noise(n + 20) * 320
            let canopyY = 8 + sin(x * 0.03) * 9
            let y = canopyY + noise(n + 83) * 25
            let sway = sin(t * 0.17 + x * 0.03) * 0.65
            p.line(x + sway, y, x + sway + 1.25, y - 0.75, i % 3 == 0 ? 0x64845A : 0x375D42, 0.58, width: 0.5)
            p.rect(x + sway + 1, y + 0.5, 1, 0.5, 0x294A37, 0.7)
        }
        p.line(44, 65, 52, 58, 0x344836, 0.7, width: 0.5)
        p.line(51, 59, 55, 53, 0x344836, 0.7)
        p.line(268, 87, 255, 77, 0x344836, 0.7, width: 0.5)
        p.line(259, 80, 251, 81, 0x344836, 0.7)

        // Small lantern, roots, mushrooms, and ferns reward a closer look.
        p.rect(62, 50, 1, 17, 0x697056)
        p.rect(58, 66, 9, 2, 0x3F493B)
        p.rect(59, 68, 7, 8, 0xAA945C)
        p.rect(61, 69, 3, 6, 0xE0C17C)
        p.rect(58, 76, 9, 2, 0x3F493B)
        p.oval(62, 73, 13, 14, 0xD4B673, 0.045)
        p.glow(62, 72, 0xF0D38F, 0.5)
        mushroom(p, 64, 146, 0xB88470)
        mushroom(p, 73, 150, 0xA47364)
        mushroom(p, 237, 137, 0xB49C70)
        p.oval(218, 153, 11, 5, 0x30473A)
        p.rect(211, 149, 13, 2, 0x57664C)
        p.rect(214, 148, 6, 1, 0x758060)
        for i in 0..<9 {
            let x = Double(i) * 9 - 2
            let y = 175 - noise(Double(i)) * 9
            fern(p, x, y, height: 9 + Int(noise(Double(i + 50)) * 8))
        }
        for i in 0..<5 { fern(p, 261 + Double(i) * 13, 179 - Double(i % 2) * 4, height: 13 + i % 4) }

        for i in 0..<31 {
            let n = Double(i) + seed * 21
            let x = 48 + noise(n) * 213 + sin(t * 0.22 + n * 2) * 6
            let y = 57 + noise(n + 79) * 100 + cos(t * 0.28 + n) * 5
            let pulse = 0.12 + 0.88 * pow(0.5 + 0.5 * sin(t * 0.65 + n * 1.4), 2)
            p.glow(x, y, i % 4 == 0 ? 0xB4D8A0 : 0xD5D58B, pulse)
        }
    }

    private static func mushroom(_ p: Canvas, _ x: Double, _ y: Double, _ cap: UInt32) {
        p.rect(x, y - 4, 2, 5, 0x9C9E7D)
        p.rect(x - 3, y - 6, 8, 2, cap)
        p.rect(x - 1, y - 8, 4, 2, cap)
        p.rect(x, y - 7, 1, 1, 0xD1BE94)
    }

    private static func fern(_ p: Canvas, _ x: Double, _ y: Double, height: Int) {
        p.line(x, y - Double(height), x + 0.75, y, 0x557547, 1, width: 0.5)
        for row in stride(from: 2, through: height - 1, by: 3) {
            let width = Double(2 + row / 3)
            let leafY = y - Double(height - row)
            p.line(x, leafY, x - width, leafY - 1.5, 0x3D633F, 1, width: 0.5)
            p.line(x + 0.5, leafY, x + width, leafY - 2, 0x52774A, 1, width: 0.5)
            p.line(x + 0.5, leafY + 0.5, x + width - 0.5, leafY - 0.75, 0x658753, 0.5)
        }
    }

    private static func starVoyage(_ p: Canvas, _ t: Double, _ seed: Double) {
        p.sky([0x111529, 0x171A31, 0x1D213A, 0x20233D, 0x202039, 0x191D33])

        // Sparse stepped nebula clouds remain subtle enough to leave the stars clear.
        for i in 0..<15 {
            let n = Double(i)
            let x = 42 + n * 17 + sin(t * 0.008) * 3
            let y = 51 + sin(n * 0.31) * 39
            p.oval(x, y, 24, 9, i % 2 == 0 ? 0x594367 : 0x39516B, 0.018)
            p.rect(x - 13, y, 28, 0.5, 0x74759B, 0.018)
        }
        for i in 0..<243 {
            let n = Double(i) + seed * 43
            let speed = i % 5 == 0 ? 1.9 : 0.45
            let x = wrap(noise(n) * 332 - t * speed, 332) - 6
            let y = noise(n + 82) * 180
            let twinkle = 0.45 + 0.25 * sin(t * 0.4 + n)
            p.rect(x, y, i % 7 == 0 ? 0.5 : 0.25, i % 7 == 0 ? 0.5 : 0.25,
                   i % 3 == 0 ? 0x9DACC7 : 0xC9C4D1, twinkle)
            if i % 19 == 0 {
                p.rect(x - 0.75, y, 2, 0.25, 0xB4C4D9, 0.3)
                p.rect(x, y - 0.75, 0.25, 2, 0xB4C4D9, 0.3)
            }
        }

        let planetX = 247.0 + sin(t * 0.009 + seed) * 3
        let planetY = 56.0
        planetRing(p, planetX, planetY, front: false)
        p.oval(planetX, planetY, 23, 23, 0x645B7F)
        p.oval(planetX - 4, planetY - 2, 18, 21, 0x897996)
        p.rect(planetX - 17, planetY - 14, 24, 2, 0xA593A5)
        p.rect(planetX - 21, planetY - 8, 29, 3, 0x9A879E)
        p.rect(planetX - 22, planetY - 2, 29, 2, 0x776985)
        p.rect(planetX - 21, planetY + 4, 32, 3, 0xA18A9B)
        p.rect(planetX - 18, planetY + 12, 25, 2, 0x76677F)
        p.rect(planetX - 12, planetY + 17, 18, 2, 0x938094)
        for row in 0..<43 {
            let dy = Double(row) - 21
            let halfWidth = sqrt(max(0, 23 * 23 - dy * dy))
            let shift = sin(t * 0.025 + dy * 0.4) * 0.5
            p.rect(planetX - halfWidth + 1 + shift, planetY + dy,
                   halfWidth * 1.3, 0.25, row % 3 == 0 ? 0xD0B4BF : 0x4B4D6F, 0.18)
        }
        planetRing(p, planetX, planetY, front: true)

        p.oval(55, 39, 10, 10, 0x42657B)
        p.oval(52, 37, 7, 8, 0x739694)
        p.rect(48, 33, 7, 2, 0x9BB4A4)
        p.rect(47, 39, 9, 2, 0x658A8A)
        p.rect(51, 44, 6, 2, 0x557B81)
        for i in 0..<15 {
            let n = Double(i)
            p.rect(48 + noise(n) * 9, 32 + noise(n + 8) * 12, 0.5 + noise(n + 20), 0.25, 0xAAC3AF, 0.5)
        }

        // A compact exploratory ship, with a readable lit hull and animated drive.
        let shipX = 120.0 + sin(t * 0.18 + seed) * 3
        let shipY = 104.0 + sin(t * 0.27 + 1) * 3
        let flame = 12.0 + (sin(t * 3.1) + sin(t * 2.3)) * 2
        p.rect(shipX - 38 - flame, shipY - 1, flame + 8, 3, 0x527CB3, 0.25)
        p.rect(shipX - 31 - flame, shipY - 2, flame, 5, 0x608DBA, 0.65)
        p.rect(shipX - 31 - flame * 0.65, shipY - 1, flame * 0.65, 3, 0xA6CAD3)
        p.rect(shipX - 34, shipY, 4, 1, 0xE0E5CE)
        p.rect(shipX - 28, shipY - 12, 7, 10, 0x596D82)
        p.rect(shipX - 25, shipY - 15, 4, 4, 0x8EA1AE)
        p.rect(shipX - 27, shipY + 3, 7, 10, 0x465C74)
        p.rect(shipX - 24, shipY + 12, 4, 3, 0x768DA0)
        p.rect(shipX - 31, shipY - 4, 10, 9, 0x354D65)
        p.rect(shipX - 31, shipY - 3, 3, 7, 0xA7B5B9)
        p.rect(shipX - 25, shipY - 6, 32, 13, 0x7E93A3)
        p.rect(shipX - 17, shipY - 9, 20, 3, 0xB6C5C6)
        p.rect(shipX - 23, shipY - 6, 31, 3, 0xC5CECB)
        p.rect(shipX - 22, shipY + 4, 27, 4, 0x4F667D)
        p.rect(shipX + 7, shipY - 4, 7, 9, 0xA9B9C0)
        p.rect(shipX + 14, shipY - 1, 4, 3, 0x859BAA)
        p.rect(shipX - 8, shipY - 8, 10, 4, 0x426E88)
        p.rect(shipX - 6, shipY - 8, 6, 2, 0x80BCC2)
        p.rect(shipX - 15, shipY - 1, 11, 2, 0xC28F81)
        p.rect(shipX - 16, shipY + 1, 5, 2, 0x8E665F)
        p.rect(shipX - 2, shipY + 1, 2, 2, 0x2F485C)
        p.rect(shipX + 4, shipY - 2, 2, 1, 0xD2D9C4)
        p.line(shipX - 24, shipY - 12, shipX - 22, shipY - 5, 0xC0CCD0, 0.7, width: 0.5)
        p.line(shipX - 23, shipY + 5, shipX - 22, shipY + 13, 0xA3B7BF, 0.6, width: 0.5)
        p.line(shipX - 24, shipY - 4, shipX + 7, shipY - 4, 0xF0EEE0, 0.6)
        p.line(shipX + 8, shipY - 3.5, shipX + 15, shipY - 0.5, 0xDBE3D8, 0.7, width: 0.5)
        p.line(shipX - 8, shipY - 7.75, shipX - 3, shipY - 7.75, 0xD0E5DD, 0.75)
        p.line(shipX - 7, shipY - 7, shipX - 4.5, shipY - 4.5, 0x96D5D0, 0.5)
        p.rect(shipX - 17.75, shipY + 2.5, 7, 0.25, 0xE1DAC7, 0.6)
        p.rect(shipX - 17.75, shipY + 2.5, 0.25, 1.25, 0x344C61)
        p.rect(shipX - 10.75, shipY + 2.5, 0.25, 1.25, 0x344C61)
        for i in 0..<10 {
            let dx = Double(i) * 2.75 - 23
            p.rect(shipX + dx, shipY + 3.25, 0.25, 0.25, 0xD3D7CD, 0.8)
            if i < 4 { p.rect(shipX - 29 + Double(i) * 0.75, shipY - 2, 0.25, 4.5, 0x223C54, 0.7) }
        }
        for i in 0..<5 {
            let n = Double(i)
            p.line(shipX - 33, shipY - 1 + n * 0.5,
                   shipX - 31 - flame * (0.65 + n * 0.06), shipY + sin(t * 2.8 + n) * 0.6,
                   0xC9DCD8, 0.22)
        }
        p.glow(shipX - 23, shipY - 12, 0xD0A59B, 0.6)

        // Slow foreground rocks and faster dust give the voyage gentle parallax.
        for i in 0..<3 {
            let n = Double(i)
            let x = wrap(284 + n * 137 - t * (1.4 + n * 0.35) + seed * 15, 420) - 48
            let y = 150 + n * 11
            let radius = 12 + i * 4
            p.oval(x, y, radius, radius - 3, 0x30384E)
            p.oval(x - 3, y - 3, radius - 4, radius - 7, 0x444D61)
            p.rect(x - Double(radius) + 5, y - 6, Double(radius), 2, 0x5E6576)
            p.oval(x + 4, y + 1, 3, 2, 0x252D43)
            p.rect(x - 5, y + 5, 4, 2, 0x232C40)
        }
        for i in 0..<14 {
            let n = Double(i) + seed * 5
            let x = wrap(noise(n) * 340 - t * 6, 340) - 10
            p.rect(x, 29 + noise(n + 16) * 146, 2, 1, 0x71859F, 0.3)
        }
    }

    private static func meteorShower(_ p: Canvas, _ t: Double, _ seed: Double) {
        p.sky([0x15182E, 0x1E2340, 0x2B2E4E, 0x383A58, 0x454458, 0x2A3843])

        // The milky band is built from small translucent terraces, never a bitmap.
        for i in 0..<23 {
            let n = Double(i)
            let x = 9 + n * 14
            let y = 8 + n * 3.4 + sin(n * 0.4) * 7
            p.oval(x, y, 18, 7, 0x9F92AD, 0.014)
            for j in 0..<7 {
                let k = n * 7 + Double(j)
                p.rect(x - 11 + noise(k) * 22, y - 5 + noise(k + 17) * 10,
                       0.25, 0.25, 0xB6ABC1, 0.16 + noise(k + 10) * 0.18)
            }
        }
        for i in 0..<287 {
            let n = Double(i) + seed * 23
            let x = noise(n) * 320
            let y = noise(n + 52) * 147
            let alpha = 0.25 + noise(n + 91) * 0.34 + sin(t * 0.37 + n) * 0.11
            p.rect(x, y, i % 9 == 0 ? 0.5 : 0.25, 0.25, i % 4 == 0 ? 0xAFC2D9 : 0xD2C8CF, alpha)
            if i % 27 == 0 { p.glow(x, y, 0xD5D9D3, 0.65) }
        }

        // Each meteor travels diagonally through the common world, not a local
        // screen. An always-active pair is joined by short, staggered showers.
        for i in 0..<11 {
            let n = Double(i)
            let period = i < 2 ? 20.0 : 38.0
            let offset = i < 2 ? n * 10 : 4 + (n - 2) * 0.78
            let elapsed = wrap(t + seed * 2 - offset, period)
            let duration = i < 2 ? 13.0 : 7.5
            guard elapsed < duration else { continue }
            let progress = elapsed / duration
            let startX = -92 + noise(n + seed * 3 + 42) * 228
            let x = startX + progress * 310
            let y = -30 + progress * 213
            let visibility = min(1, elapsed * 2) * min(1, (duration - elapsed) * 1.4)
            let length = i < 2 ? 21 : 30
            for step in 0..<(length * 4) {
                let distance = Double(step) / 4
                let alpha = pow(1 - distance / Double(length), 1.6) * visibility
                p.rect(x - distance * 1.45, y - distance, 0.75, 0.5,
                       step < 16 ? 0xECE1C6 : (i % 3 == 0 ? 0xB49FC9 : 0x97BFCC), alpha * 0.85)
                if step % 3 == 0 {
                    p.rect(x - distance * 1.45, y - distance + 0.75, 0.25, 0.25, 0x99A6CA, alpha * 0.25)
                }
            }
            p.glow(x, y, i % 3 == 0 ? 0xE7D3C5 : 0xD5E3D6, visibility)
        }

        // The sleeping valley occupies only the bottom, keeping long sky routes.
        for i in 0..<640 {
            let x = Double(i) / 2
            let n = x / 5
            let ridge = 136 + sin(n * 0.12 + 1) * 9 + sin(n * 0.35) * 4 + sin(n * 1.7) * 0.5
            p.rect(x, ridge, 0.5, 181 - ridge, 0x283441)
            p.rect(x, ridge, 0.5, 0.25, 0x677184, 0.35)
            let near = 156 + sin(n * 0.14 - 1) * 7 + cos(n * 0.24) * 4 + sin(n * 2.7) * 0.5
            p.rect(x, near, 0.5, 181 - near, 0x182D35)
        }
        p.rect(102, 166, 105, 14, 0x344953)
        for i in 0..<15 {
            let n = Double(i)
            let width = 5 + noise(n) * 15
            p.rect(110 + noise(n + 50) * 88 + sin(t * 0.4 + n) * 2,
                   168 + noise(n + 19) * 12, width, 1, 0x697586, 0.3)
        }
        for i in 0..<16 {
            let n = Double(i)
            let x = n < 8 ? n * 12 - 6 : 232 + (n - 8) * 13
            let base = 179 - noise(n + 60) * 8
            let height = 10 + noise(n + 27) * 14
            p.rect(x, base - height, 2, height, 0x132930)
            for row in 0..<5 {
                let w = Double(row + 1) * 2
                p.rect(x - w / 2, base - height + Double(row) * height / 6, w + 2, 3, 0x132930)
            }
        }
        // A tiny warm cabin is the only light on the ground.
        p.rect(225, 156, 15, 11, 0x34413E)
        p.rect(222, 155, 21, 3, 0x152B32)
        p.rect(225, 152, 15, 3, 0x152B32)
        p.rect(228, 150, 9, 2, 0x152B32)
        p.rect(228, 160, 3, 3, 0xD3B478)
        p.rect(229.25, 160, 0.25, 3, 0x5C6658)
        p.rect(228, 161.25, 3, 0.25, 0x5C6658)
        for i in 0..<8 { p.rect(225, 158 + Double(i), 15, 0.25, 0x71806C, 0.25) }
        p.rect(235, 160, 2, 7, 0x182C32)
        p.glow(229, 161, 0xD9BC80, 0.5)
    }

    private static func planetRing(_ p: Canvas, _ x: Double, _ y: Double, front: Bool) {
        let start = front ? 0.0 : Double.pi
        let tilt = -0.23
        for band in 0..<4 {
            let rx = 39 + Double(band) * 1.5
            let ry = 7 + Double(band) * 0.35
            var previous: (Double, Double)?
            for step in 0...160 {
                let angle = start + Double(step) / 160 * Double.pi
                let px = cos(angle) * rx
                let py = sin(angle) * ry
                let point = (x + px * cos(tilt) - py * sin(tilt),
                             y + 3 + px * sin(tilt) + py * cos(tilt))
                if let previous {
                    p.line(previous.0, previous.1, point.0, point.1,
                           band % 2 == 0 ? 0xB9A9B4 : 0x7B7A98,
                           front ? 0.64 : 0.36, width: band == 0 ? 0.75 : 0.5)
                }
                previous = point
            }
        }
    }
}
