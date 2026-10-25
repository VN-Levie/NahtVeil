#!/usr/bin/env swift
import AppKit
import Foundation

// Authoring source for the NahtVeil brand. Run from the project root:
//     swift scripts/make-icons.swift
// Generate choice artwork while leaving the installed/default artwork untouched:
//     swift scripts/make-icons.swift --variants-only
// All geometry uses a top-left origin. No third-party artwork or fonts are used.

let fileManager = FileManager.default
let projectURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let brandURL = projectURL.appendingPathComponent("Resources/Brand", isDirectory: true)
try fileManager.createDirectory(at: brandURL, withIntermediateDirectories: true)

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: alpha)
}

// Core Graphics shadows use device pixels rather than the transformed artwork
// coordinates. Scale them explicitly so 16px ICNS representations stay clean.
func renderScale(_ context: CGContext) -> CGFloat {
    hypot(context.ctm.a, context.ctm.b)
}

func polygon(_ points: [(CGFloat, CGFloat)]) -> CGPath {
    let path = CGMutablePath()
    guard let first = points.first else { return path }
    path.move(to: CGPoint(x: first.0, y: first.1))
    for point in points.dropFirst() {
        path.addLine(to: CGPoint(x: point.0, y: point.1))
    }
    path.closeSubpath()
    return path
}

// A single connected silhouette keeps the little stair steps crisp at every size.
let letterPoints: [(CGFloat, CGFloat)] = [
    (0,0), (2,0), (2,1), (3,1), (3,2), (4,2), (4,3), (5,3),
    (5,4), (6,4), (6,0), (8,0), (8,7), (6,7), (6,6), (5,6),
    (5,5), (4,5), (4,4), (3,4), (3,3), (2,3), (2,7), (0,7)
]
let arcPoints: [(CGFloat, CGFloat)] = [
    (576,228), (416,228), (416,260), (352,260), (352,292), (304,292),
    (304,340), (272,340), (272,404), (240,404), (240,628), (272,628),
    (272,692), (304,692), (304,740), (368,740), (368,772), (432,772),
    (432,804), (608,804), (608,772), (672,772), (672,740), (720,740),
    (720,708), (752,708), (752,644), (720,644), (720,676), (688,676),
    (688,708), (624,708), (624,740), (448,740), (448,708), (384,708),
    (384,676), (336,676), (336,612), (304,612), (304,420), (336,420),
    (336,356), (368,356), (368,324), (432,324), (432,292), (576,292)
]
let starPoints: [(CGFloat, CGFloat)] = [
    (736,250), (760,250), (760,274), (784,274), (784,298), (760,298),
    (760,322), (736,322), (736,298), (712,298), (712,274), (736,274)
]

func fill(_ path: CGPath, in context: CGContext, color: CGColor) {
    context.addPath(path)
    context.setFillColor(color)
    context.fillPath()
}

func gradient(_ path: CGPath, in context: CGContext, colors: [CGColor],
              start: CGPoint, end: CGPoint) {
    context.saveGState()
    context.addPath(path)
    context.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: colors as CFArray, locations: nil)!
    context.drawLinearGradient(gradient, start: start, end: end,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    context.restoreGState()
}

func drawAppIcon(in context: CGContext) {
    let tile = CGPath(roundedRect: CGRect(x: 72, y: 72, width: 880, height: 880),
                      cornerWidth: 198, cornerHeight: 198, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12 * renderScale(context)), blur: 20 * renderScale(context),
                      color: color(0x090D21, alpha: 0.20))
    fill(tile, in: context, color: color(0x11162D))
    context.restoreGState()
    gradient(tile, in: context,
             colors: [color(0x303B63), color(0x1B2343), color(0x10162D)],
             start: CGPoint(x: 160, y: 90), end: CGPoint(x: 805, y: 940))
    context.addPath(tile)
    context.setStrokeColor(color(0xABB9F8, alpha: 0.16))
    context.setLineWidth(2)
    context.strokePath()

    gradient(polygon(arcPoints), in: context,
             colors: [color(0x8F9FE5, alpha: 0.45), color(0x7375B8, alpha: 0.23)],
             start: CGPoint(x: 310, y: 228), end: CGPoint(x: 670, y: 804))

    let letter = polygon(letterPoints.map { (320 + $0.0 * 48, 344 + $0.1 * 48) })
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -8 * renderScale(context)), blur: 0,
                      color: color(0x070D26, alpha: 0.35))
    fill(letter, in: context, color: color(0xE4E7FF))
    context.restoreGState()
    gradient(letter, in: context,
             colors: [color(0xF4F2FF), color(0xCCD6FF), color(0x92DFDC)],
             start: CGPoint(x: 350, y: 344), end: CGPoint(x: 680, y: 700))
    fill(polygon(starPoints), in: context, color: color(0x8AE4D9))
    // A single quiet lavender pixel answers the teal sparkle without extra detail.
    fill(CGPath(rect: CGRect(x: 784, y: 346, width: 16, height: 16), transform: nil),
         in: context, color: color(0xBDB8F0, alpha: 0.75))
}

func drawMenuIcon(in context: CGContext) {
    // Integer-aligned, 14 × 14 pt template glyph. macOS supplies its active tint.
    let points: [(CGFloat, CGFloat)] = [
        (2,2), (6,2), (6,4), (8,4), (8,6), (10,6), (10,8), (12,8),
        (12,2), (16,2), (16,16), (12,16), (12,12), (10,12), (10,10),
        (8,10), (8,8), (6,8), (6,16), (2,16)
    ]
    context.setShouldAntialias(false)
    fill(polygon(points), in: context, color: color(0x000000))
}

func writePNG(size: Int, logicalSize: CGFloat, to url: URL,
              draw: (CGContext) -> Void) throws {
    guard let context = CGContext(data: nil, width: size, height: size,
                                  bitsPerComponent: 8, bytesPerRow: size * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        throw NSError(domain: "NahtVeil.Icons", code: 1,
                      userInfo: [NSLocalizedDescriptionKey: "Could not create the image context."])
    }
    context.translateBy(x: 0, y: CGFloat(size))
    let scale = CGFloat(size) / logicalSize
    context.scaleBy(x: scale, y: -scale)
    draw(context)
    guard let image = context.makeImage(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        throw NSError(domain: "NahtVeil.Icons", code: 2,
                      userInfo: [NSLocalizedDescriptionKey: "Could not encode the PNG image."])
    }
    try data.write(to: url)
}

func svgPoints(_ points: [(CGFloat, CGFloat)]) -> String {
    points.map { "\(Int($0.0)),\(Int($0.1))" }.joined(separator: " ")
}

func makeICNS(at destination: URL, draw: (CGContext) -> Void) throws {
    let temporaryURL = fileManager.temporaryDirectory.appendingPathComponent("NahtVeil-icons-\(UUID().uuidString)", isDirectory: true)
    let iconsetURL = temporaryURL.appendingPathComponent("AppIcon.iconset", isDirectory: true)
    try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: temporaryURL) }
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let suffix = scale == 2 ? "@2x" : ""
            let name = "icon_\(points)x\(points)\(suffix).png"
            try writePNG(size: points * scale, logicalSize: 1024,
                         to: iconsetURL.appendingPathComponent(name), draw: draw)
        }
    }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    process.arguments = ["-c", "icns", iconsetURL.path, "-o", destination.path]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NSError(domain: "NahtVeil.Icons", code: Int(process.terminationStatus),
                      userInfo: [NSLocalizedDescriptionKey: "iconutil could not build \(destination.lastPathComponent)."])
    }
}

func generateDefaultIcons() throws {
let svg = """
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>NahtVeil application icon</title>
  <defs>
    <linearGradient id="midnight" x1="160" y1="90" x2="805" y2="940" gradientUnits="userSpaceOnUse">
      <stop stop-color="#303B63"/><stop offset=".5" stop-color="#1B2343"/><stop offset="1" stop-color="#10162D"/>
    </linearGradient>
    <linearGradient id="veil" x1="310" y1="228" x2="670" y2="804" gradientUnits="userSpaceOnUse">
      <stop stop-color="#8F9FE5" stop-opacity=".45"/><stop offset="1" stop-color="#7375B8" stop-opacity=".23"/>
    </linearGradient>
    <linearGradient id="letter" x1="350" y1="344" x2="680" y2="700" gradientUnits="userSpaceOnUse">
      <stop stop-color="#F4F2FF"/><stop offset=".5" stop-color="#CCD6FF"/><stop offset="1" stop-color="#92DFDC"/>
    </linearGradient>
    <filter id="tile-shadow" x="-10%" y="-10%" width="120%" height="125%"><feDropShadow dx="0" dy="12" stdDeviation="10" flood-color="#090D21" flood-opacity=".20"/></filter>
  </defs>
  <rect x="72" y="72" width="880" height="880" rx="198" fill="url(#midnight)" stroke="#ABB9F8" stroke-opacity=".16" stroke-width="2" filter="url(#tile-shadow)"/>
  <polygon points="\(svgPoints(arcPoints))" fill="url(#veil)"/>
  <polygon points="\(svgPoints(letterPoints.map { (320 + $0.0 * 48, 352 + $0.1 * 48) }))" fill="#070D26" fill-opacity=".35"/>
  <polygon points="\(svgPoints(letterPoints.map { (320 + $0.0 * 48, 344 + $0.1 * 48) }))" fill="url(#letter)"/>
  <polygon points="\(svgPoints(starPoints))" fill="#8AE4D9"/>
  <rect x="784" y="346" width="16" height="16" fill="#BDB8F0" fill-opacity=".75"/>
</svg>
"""
try svg.write(to: brandURL.appendingPathComponent("AppIcon.svg"), atomically: true, encoding: .utf8)
let menuSVG = """
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
  <title>NahtVeil menu template</title>
  <path fill="#000" d="M2 2H6V4H8V6H10V8H12V2H16V16H12V12H10V10H8V8H6V16H2Z"/>
</svg>
"""
try menuSVG.write(to: brandURL.appendingPathComponent("MenuIcon.svg"), atomically: true, encoding: .utf8)

try writePNG(size: 1024, logicalSize: 1024,
             to: brandURL.appendingPathComponent("AppIcon-1024.png"), draw: drawAppIcon)
try writePNG(size: 18, logicalSize: 18,
             to: brandURL.appendingPathComponent("MenuIcon.png"), draw: drawMenuIcon)
try writePNG(size: 36, logicalSize: 18,
             to: brandURL.appendingPathComponent("MenuIcon@2x.png"), draw: drawMenuIcon)

try makeICNS(at: brandURL.appendingPathComponent("AppIcon.icns"), draw: drawAppIcon)
print("Generated AppIcon.icns, AppIcon-1024.png, MenuIcon.png, MenuIcon@2x.png, and editable SVGs in Resources/Brand.")
}

// MARK: - Alternative icon studies

func drawTile(in context: CGContext, colors: [CGColor], edge: CGColor) {
    let tile = CGPath(roundedRect: CGRect(x: 72, y: 72, width: 880, height: 880),
                      cornerWidth: 198, cornerHeight: 198, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12 * renderScale(context)), blur: 20 * renderScale(context),
                      color: color(0x090D21, alpha: 0.20))
    fill(tile, in: context, color: colors.last!)
    context.restoreGState()
    gradient(tile, in: context, colors: colors,
             start: CGPoint(x: 160, y: 90), end: CGPoint(x: 805, y: 940))
    context.addPath(tile)
    context.setStrokeColor(edge)
    context.setLineWidth(2)
    context.strokePath()
}

func glow(_ path: CGPath, in context: CGContext, tint: CGColor, blur: CGFloat) {
    context.saveGState()
    context.setShadow(offset: .zero, blur: blur * renderScale(context), color: tint)
    fill(path, in: context, color: tint)
    context.restoreGState()
}

func drawPortalIcon(in context: CGContext) {
    drawTile(in: context,
             colors: [color(0x173954), color(0x102A41), color(0x0A1C32)],
             edge: color(0x8CEFEF, alpha: 0.19))

    // The frame is a continuous square portal with cut, pixel-sized corners.
    let outer = polygon([(304,220),(720,220),(720,252),(768,252),(768,300),
                         (800,300),(800,724),(768,724),(768,772),(720,772),
                         (720,804),(304,804),(304,772),(256,772),(256,724),
                         (224,724),(224,300),(256,300),(256,252),(304,252)])
    let inner = polygon([(328,284),(696,284),(696,316),(736,316),(736,708),
                         (696,708),(696,740),(328,740),(328,708),(288,708),
                         (288,316),(328,316)])
    let frame = CGMutablePath()
    frame.addPath(outer)
    frame.addPath(inner)
    context.saveGState()
    context.setShadow(offset: .zero, blur: 42 * renderScale(context), color: color(0x4DE6E0, alpha: 0.43))
    context.addPath(frame)
    context.setFillColor(color(0x4AD6D7))
    context.drawPath(using: .eoFill)
    context.restoreGState()
    context.saveGState()
    context.addPath(frame)
    context.clip(using: .evenOdd)
    gradient(outer, in: context,
             colors: [color(0xB8FCF1), color(0x5CDAD8), color(0x359FB5)],
             start: CGPoint(x: 240, y: 220), end: CGPoint(x: 780, y: 804))
    context.restoreGState()

    // A wider negative gap separates this bright monogram from its glowing frame.
    let letter = polygon(letterPoints.map { (336 + $0.0 * 44, 358 + $0.1 * 44) })
    glow(letter, in: context, tint: color(0x6FE9EF, alpha: 0.16), blur: 24)
    gradient(letter, in: context,
             colors: [color(0xF3FFFA), color(0xB5F6EB), color(0x82E3E6)],
             start: CGPoint(x: 336, y: 358), end: CGPoint(x: 688, y: 666))
    // Small breaks in the luminous rim give it a portal's sense of depth.
    fill(CGPath(rect: CGRect(x: 224, y: 480, width: 64, height: 64), transform: nil),
         in: context, color: color(0x17354C))
    fill(CGPath(rect: CGRect(x: 736, y: 480, width: 64, height: 64), transform: nil),
         in: context, color: color(0x122C43))
    fill(CGPath(rect: CGRect(x: 240, y: 496, width: 32, height: 32), transform: nil),
         in: context, color: color(0xBAF8ED))
    fill(CGPath(rect: CGRect(x: 752, y: 496, width: 32, height: 32), transform: nil),
         in: context, color: color(0x98EDE5))
}

func drawCometIcon(in context: CGContext) {
    drawTile(in: context,
             colors: [color(0x594269), color(0x392A55), color(0x211D3C)],
             edge: color(0xF2C6E0, alpha: 0.19))
    // Two short fragments and a trailing staircase suggest a comet's travel.
    let trail = polygon([(216,688),(248,688),(248,656),(280,656),(280,624),
                         (312,624),(312,592),(344,592),(344,560),(376,560),
                         (376,592),(344,592),(344,624),(312,624),(312,656),
                         (280,656),(280,688),(248,688),(248,720),(216,720)])
    gradient(trail, in: context,
             colors: [color(0xF7AFAD, alpha: 0.08), color(0xF7AFAD, alpha: 0.40)],
             start: CGPoint(x: 216, y: 720), end: CGPoint(x: 376, y: 560))
    fill(CGPath(rect: CGRect(x: 224, y: 768, width: 32, height: 32), transform: nil),
         in: context, color: color(0xF5A5B5, alpha: 0.38))
    fill(CGPath(rect: CGRect(x: 192, y: 816, width: 16, height: 16), transform: nil),
         in: context, color: color(0xE6AFF0, alpha: 0.24))

    let letter = polygon(letterPoints.map { (288 + $0.0 * 52, 364 + $0.1 * 52) })
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10 * renderScale(context)), blur: 0,
                      color: color(0x191529, alpha: 0.35))
    fill(letter, in: context, color: color(0xD7C2FA))
    context.restoreGState()
    gradient(letter, in: context,
             colors: [color(0xFFD0B5), color(0xEDAFCB), color(0xC8B8FF)],
             start: CGPoint(x: 288, y: 628), end: CGPoint(x: 704, y: 364))

    let comet = polygon([(640,208),(664,208),(664,256),(688,256),(688,280),
                         (736,280),(736,304),(688,304),(688,328),(664,328),
                         (664,376),(640,376),(640,328),(616,328),(616,304),
                         (568,304),(568,280),(616,280),(616,256),(640,256)])
    glow(comet, in: context, tint: color(0xFFD5B7, alpha: 0.18), blur: 44)
    gradient(comet, in: context,
             colors: [color(0xFFF2D7), color(0xFFC5B0)],
             start: CGPoint(x: 628, y: 208), end: CGPoint(x: 680, y: 376))
    fill(CGPath(rect: CGRect(x: 760, y: 224, width: 24, height: 24), transform: nil),
         in: context, color: color(0xD9C4FB, alpha: 0.80))
    fill(CGPath(rect: CGRect(x: 280, y: 272, width: 16, height: 16), transform: nil),
         in: context, color: color(0xFFD6BA, alpha: 0.62))
}

func drawTideIcon(in context: CGContext) {
    drawTile(in: context,
             colors: [color(0x245A64), color(0x163E50), color(0x102A40)],
             edge: color(0xB1ECDD, alpha: 0.17))

    // Broad, quiet ripples keep the water idea readable without tiny decoration.
    let ripple = polygon([(232,628),(264,628),(264,692),(312,692),(312,724),
                          (376,724),(376,756),(648,756),(648,724),(712,724),
                          (712,692),(760,692),(760,628),(792,628),(792,708),
                          (744,708),(744,756),(680,756),(680,788),(344,788),
                          (344,756),(280,756),(280,708),(232,708)])
    gradient(ripple, in: context,
             colors: [color(0x6CC9BF, alpha: 0.32), color(0x75CFC2, alpha: 0.14)],
             start: CGPoint(x: 232, y: 628), end: CGPoint(x: 792, y: 788))
    fill(CGPath(rect: CGRect(x: 408, y: 820, width: 208, height: 16), transform: nil),
         in: context, color: color(0x7DDAC9, alpha: 0.16))

    // Chamfered, stepped ends soften the N into a ribbon of water.
    let letter = polygon([(288,384),(320,384),(320,336),(400,336),(400,384),
                          (448,384),(448,432),(496,432),(496,480),(544,480),
                          (544,528),(592,528),(592,336),(672,336),(672,368),
                          (704,368),(704,656),(672,656),(672,704),(592,704),
                          (592,656),(544,656),(544,608),(496,608),(496,560),
                          (448,560),(448,512),(400,512),(400,704),(320,704),
                          (320,672),(288,672)])
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -8 * renderScale(context)), blur: 0,
                      color: color(0x082D3C, alpha: 0.4))
    fill(letter, in: context, color: color(0x9FE3D2))
    context.restoreGState()
    gradient(letter, in: context,
             colors: [color(0xD3F5DF), color(0x93DAC9), color(0x70BFBE)],
             start: CGPoint(x: 310, y: 336), end: CGPoint(x: 704, y: 704))

    // A tiny coral koi replaces the sparkle used by the celestial variants.
    let koi = polygon([(648,264),(680,264),(680,240),(728,240),(728,264),
                       (752,264),(752,240),(776,240),(776,312),(752,312),
                       (752,288),(728,288),(728,312),(680,312),(680,288),(648,288)])
    gradient(koi, in: context, colors: [color(0xFFD2AF), color(0xECA68E)],
             start: CGPoint(x: 648, y: 240), end: CGPoint(x: 776, y: 312))
    fill(CGPath(rect: CGRect(x: 676, y: 268, width: 8, height: 8), transform: nil),
         in: context, color: color(0x24464D))
    fill(CGPath(rect: CGRect(x: 256, y: 292, width: 48, height: 16), transform: nil),
         in: context, color: color(0xA9E2D1, alpha: 0.22))
}

struct IconVariant {
    let name: String
    let label: String
    let draw: (CGContext) -> Void
}

let variants = [
    IconVariant(name: "moonN", label: "1   Moon N", draw: drawAppIcon),
    IconVariant(name: "portalN", label: "2   Portal N", draw: drawPortalIcon),
    IconVariant(name: "cometN", label: "3   Comet N", draw: drawCometIcon),
    IconVariant(name: "tideN", label: "4   Tide N", draw: drawTideIcon)
]

func generateVariants() throws {
    let variantsURL = brandURL.appendingPathComponent("Variants", isDirectory: true)
    try fileManager.createDirectory(at: variantsURL, withIntermediateDirectories: true)
    for variant in variants {
        let pngURL = variantsURL.appendingPathComponent("\(variant.name).png")
        let icnsURL = variantsURL.appendingPathComponent("\(variant.name).icns")
        if variant.name == "moonN", fileManager.fileExists(atPath: brandURL.appendingPathComponent("AppIcon.icns").path) {
            // Keep the original full-size art while exporting clean small sizes.
            try Data(contentsOf: brandURL.appendingPathComponent("AppIcon-1024.png")).write(to: pngURL)
        } else {
            try writePNG(size: 1024, logicalSize: 1024, to: pngURL, draw: variant.draw)
        }
        try makeICNS(at: icnsURL, draw: variant.draw)
        // All choices share the same precise, neutral menu-bar signature.
        try writePNG(size: 18, logicalSize: 18,
                     to: variantsURL.appendingPathComponent("\(variant.name)-MenuIcon.png"), draw: drawMenuIcon)
        try writePNG(size: 36, logicalSize: 18,
                     to: variantsURL.appendingPathComponent("\(variant.name)-MenuIcon@2x.png"), draw: drawMenuIcon)
    }

    try writePNG(size: 1440, logicalSize: 1440,
                 to: variantsURL.appendingPathComponent("choices.png")) { context in
        fill(CGPath(rect: CGRect(x: 0, y: 0, width: 1440, height: 1440), transform: nil),
             in: context, color: color(0xF2F3F6))
        for (index, variant) in variants.enumerated() {
            let x = CGFloat(index % 2) * 720
            let y = CGFloat(index / 2) * 720
            context.saveGState()
            context.translateBy(x: x + 104, y: y + 24)
            context.scaleBy(x: 0.5, y: 0.5)
            variant.draw(context)
            context.restoreGState()

            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 30, weight: .semibold),
                .foregroundColor: NSColor(cgColor: color(0x26324A))!
            ]
            let text = NSAttributedString(string: variant.label, attributes: attributes)
            let textSize = text.size()
            text.draw(at: CGPoint(x: x + (720 - textSize.width) / 2, y: y + 555))
            NSGraphicsContext.restoreGraphicsState()

            // An actual 32px sample makes each option's small-size silhouette visible.
            context.saveGState()
            context.translateBy(x: x + 344, y: y + 614)
            context.scaleBy(x: 32 / 1024, y: 32 / 1024)
            variant.draw(context)
            context.restoreGState()
        }
    }
    print("Generated moonN, portalN, cometN, tideN and the labeled choices.png in Resources/Brand/Variants.")
}

if !CommandLine.arguments.contains("--variants-only") {
    try generateDefaultIcons()
}
try generateVariants()
