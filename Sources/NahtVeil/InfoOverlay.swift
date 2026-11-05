import AppKit

enum ClockStyle: String, CaseIterable {
    case digital, minimal, pixel, analog
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .digital: return language.text("Digital", "Số")
        case .minimal: return language.text("Minimal", "Mảnh")
        case .pixel: return language.text("Pixel", "Pixel")
        case .analog: return language.text("Analog", "Kim")
        }
    }
}

enum DateDisplayStyle: String, CaseIterable {
    case full, long, medium, weekdayNumeric, dayMonth, numeric, dotted, iso
}

enum InfoAlignment: String, CaseIterable {
    case left, center, right
    var textAlignment: NSTextAlignment { self == .left ? .left : self == .right ? .right : .center }
}

/// Clock, date and message shown on top of the scene, on the primary display only.
struct InfoOverlayConfig: Equatable {
    var showClock = true
    var clockStyle: ClockStyle = .digital
    var use24Hour = true
    var showSeconds = false
    var showDate = true
    var dateStyle: DateDisplayStyle = .full
    var showMessage = false
    var message = ""
    var language: AppLanguage = .english
    var alignment: InfoAlignment = .center
    /// 0 = lowest allowed position, 1 = top.
    var vertical = 0.6
    /// Fraction of the display height kept free at the bottom for the Touch ID card.
    var bottomReserve = 0.0

    static let messageLimit = 200
    static let defaultVertical = 0.6
    var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    var hasMessage: Bool { showMessage && !trimmedMessage.isEmpty }
    var isEmpty: Bool { !showClock && !showDate && !hasMessage }
}

enum InfoOverlayRenderer {
    private typealias Block = (size: NSSize, draw: (NSPoint) -> Void)
    private static var formatters: [String: DateFormatter] = [:]

    private static func formatter(_ language: AppLanguage, _ style: DateDisplayStyle) -> DateFormatter {
        let key = "\(language.rawValue)-\(style.rawValue)"
        if let cached = formatters[key] { return cached }
        let f = DateFormatter()
        f.locale = Locale(identifier: language == .english ? "en_US" : "vi_VN")
        switch style {
        case .full: f.dateStyle = .full
        case .long: f.dateStyle = .long
        case .medium: f.dateStyle = .medium
        case .weekdayNumeric: f.setLocalizedDateFormatFromTemplate("EEEEddMMyyyy")
        case .dayMonth: f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        case .numeric: f.setLocalizedDateFormatFromTemplate("ddMMyyyy")
        case .dotted: f.dateFormat = "dd.MM.yyyy"
        case .iso: f.dateFormat = "yyyy-MM-dd"
        }
        formatters[key] = f
        return f
    }

    static func dateText(_ config: InfoOverlayConfig, date: Date) -> String {
        formatter(config.language, config.dateStyle).string(from: date)
    }

    static func timeText(_ config: InfoOverlayConfig, date: Date, calendar: Calendar = .current) -> (time: String, suffix: String?) {
        let c = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hour = c.hour ?? 0, minute = c.minute ?? 0, second = c.second ?? 0
        let seconds = config.showSeconds ? String(format: ":%02d", second) : ""
        if config.use24Hour { return (String(format: "%02d:%02d", hour, minute) + seconds, nil) }
        let symbols = formatter(config.language, .full)
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return (String(format: "%d:%02d", h12, minute) + seconds, hour < 12 ? symbols.amSymbol : symbols.pmSymbol)
    }

    // MARK: Layout

    private static func unit(_ rect: NSRect) -> CGFloat { min(rect.height, rect.width / 1.6) }

    /// Vertical band the block may occupy: below a top margin, above the Touch ID reserve.
    private static func band(_ config: InfoOverlayConfig, in rect: NSRect) -> (minY: CGFloat, maxY: CGFloat) {
        let margin = unit(rect) * 0.06
        let reserve = rect.height * CGFloat(min(0.6, max(0, config.bottomReserve)))
        return (rect.minY + max(margin, reserve), rect.maxY - margin)
    }

    private static func blocks(_ config: InfoOverlayConfig, in rect: NSRect, date: Date, color: NSColor) -> [Block] {
        let u = unit(rect)
        let wrap = rect.width * (config.alignment == .center ? 0.7 : 0.55)
        var result: [Block] = []
        if config.showClock { result.append(clockBlock(config, date: date, unit: u, color: color)) }
        if config.showDate {
            result.append(textBlock(dateText(config, date: date), font: .systemFont(ofSize: max(9, u * 0.034), weight: .medium),
                color: color, kern: u * 0.001, maxWidth: rect.width * 0.85, alignment: config.alignment))
        }
        if config.hasMessage {
            result.append(textBlock(config.trimmedMessage, font: .systemFont(ofSize: max(9, u * 0.03), weight: .regular),
                color: color.withAlphaComponent(color.alphaComponent * 0.92), kern: 0, maxWidth: wrap, alignment: config.alignment))
        }
        return result
    }

    private static func layout(_ blocks: [Block], _ config: InfoOverlayConfig, in rect: NSRect) -> NSRect {
        let gap = unit(rect) * 0.028
        let height = blocks.map(\.size.height).reduce(0, +) + gap * CGFloat(max(0, blocks.count - 1))
        let width = blocks.map(\.size.width).max() ?? 0
        let band = band(config, in: rect)
        let free = max(0, band.maxY - band.minY - height)
        let y = band.minY + free * CGFloat(min(1, max(0, config.vertical)))
        let side = rect.width * 0.06
        let x: CGFloat
        switch config.alignment {
        case .left: x = rect.minX + side
        case .center: x = rect.midX - width / 2
        case .right: x = rect.maxX - side - width
        }
        return NSRect(x: x, y: y, width: width, height: height)
    }

    /// Bounds of the whole clock/date/message group, for hit-testing a drag.
    static func groupFrame(_ config: InfoOverlayConfig, in rect: NSRect, date: Date = Date()) -> NSRect? {
        guard !config.isEmpty, rect.width > 20, rect.height > 20 else { return nil }
        return layout(blocks(config, in: rect, date: date, color: .white), config, in: rect)
    }

    /// The `vertical` value that puts the group's centre at `centerY`.
    static func vertical(forCenterY centerY: CGFloat, _ config: InfoOverlayConfig, in rect: NSRect, date: Date = Date()) -> Double {
        guard let frame = groupFrame(config, in: rect, date: date) else { return config.vertical }
        let band = band(config, in: rect)
        let free = band.maxY - band.minY - frame.height
        guard free > 0 else { return config.vertical }
        return Double(min(1, max(0, (centerY - frame.height / 2 - band.minY) / free)))
    }

    static func draw(_ config: InfoOverlayConfig, in rect: NSRect, date: Date = Date(), brightness: Double = 0.65) {
        guard !config.isEmpty, rect.width > 20, rect.height > 20 else { return }
        let u = unit(rect)
        let alpha = CGFloat(0.62 + 0.33 * min(1, max(0, brightness)))
        let items = blocks(config, in: rect, date: date, color: NSColor.white.withAlphaComponent(alpha))
        let frame = layout(items, config, in: rect)
        let gap = u * 0.028

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
        shadow.shadowBlurRadius = max(2, u * 0.012)
        shadow.shadowOffset = NSSize(width: 0, height: -max(1, u * 0.002))
        shadow.set()
        var top = frame.maxY
        for item in items {
            let x: CGFloat
            switch config.alignment {
            case .left: x = frame.minX
            case .center: x = frame.midX - item.size.width / 2
            case .right: x = frame.maxX - item.size.width
            }
            item.draw(NSPoint(x: x, y: top - item.size.height))
            top -= item.size.height + gap
        }
    }

    // MARK: Blocks

    private static func textBlock(_ text: String, font: NSFont, color: NSColor, kern: CGFloat, maxWidth: CGFloat,
                                  alignment: InfoAlignment) -> Block {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment.textAlignment; paragraph.lineBreakMode = .byWordWrapping
        let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color,
            .kern: kern, .paragraphStyle: paragraph])
        let measured = string.boundingRect(with: NSSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]).size
        let size = NSSize(width: ceil(measured.width) + 2, height: ceil(measured.height))
        return (size, { origin in
            string.draw(with: NSRect(origin: origin, size: size), options: [.usesLineFragmentOrigin, .usesFontLeading])
        })
    }

    private static func clockBlock(_ config: InfoOverlayConfig, date: Date, unit: CGFloat, color: NSColor) -> Block {
        let parts = timeText(config, date: date)
        switch config.clockStyle {
        case .digital, .minimal:
            let size = max(14, unit * (config.clockStyle == .digital ? 0.15 : 0.14))
            let base = NSFont.monospacedDigitSystemFont(ofSize: size, weight: config.clockStyle == .digital ? .semibold : .ultraLight)
            let font = config.clockStyle == .digital ? rounded(base) : base
            let time = NSAttributedString(string: parts.time, attributes: [.font: font, .foregroundColor: color,
                .kern: config.clockStyle == .minimal ? size * 0.04 : 0])
            let suffixFont = NSFont.systemFont(ofSize: size * 0.28, weight: config.clockStyle == .digital ? .semibold : .light)
            let suffix = parts.suffix.map { NSAttributedString(string: " " + $0, attributes: [.font: suffixFont, .foregroundColor: color]) }
            let timeSize = time.size(), suffixSize = suffix?.size() ?? .zero
            return (NSSize(width: ceil(timeSize.width + suffixSize.width), height: ceil(timeSize.height)), { origin in
                time.draw(at: origin)
                suffix?.draw(at: NSPoint(x: origin.x + timeSize.width, y: origin.y - font.descender + suffixFont.descender))
            })
        case .pixel:
            let cell = max(2, (unit * 0.018).rounded())
            let suffixFont = NSFont.monospacedSystemFont(ofSize: max(9, cell * 2.6), weight: .bold)
            let suffix = parts.suffix.map { NSAttributedString(string: $0, attributes: [.font: suffixFont, .foregroundColor: color]) }
            let glyphWidth = PixelFont.width(of: parts.time) * cell
            let suffixWidth = suffix.map { $0.size().width + cell * 2 } ?? 0
            return (NSSize(width: glyphWidth + suffixWidth, height: cell * 7), { origin in
                let o = NSPoint(x: origin.x.rounded(), y: origin.y.rounded())
                color.setFill()
                PixelFont.path(for: parts.time, origin: o, cell: cell).fill()
                suffix?.draw(at: NSPoint(x: o.x + glyphWidth + cell * 2, y: o.y))
            })
        case .analog:
            let diameter = unit * 0.27
            return (NSSize(width: diameter, height: diameter), { origin in
                drawAnalog(center: NSPoint(x: origin.x + diameter / 2, y: origin.y + diameter / 2), radius: diameter / 2,
                    date: date, seconds: config.showSeconds, color: color)
            })
        }
    }

    private static func rounded(_ font: NSFont) -> NSFont {
        guard let descriptor = font.fontDescriptor.withDesign(.rounded) else { return font }
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }

    private static func drawAnalog(center: NSPoint, radius: CGFloat, date: Date, seconds: Bool, color: NSColor) {
        let c = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let sec = Double(c.second ?? 0)
        let minute = Double(c.minute ?? 0) + sec / 60
        let hour = Double((c.hour ?? 0) % 12) + minute / 60

        let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        ring.lineWidth = max(1, radius * 0.025)
        color.withAlphaComponent(color.alphaComponent * 0.55).setStroke(); ring.stroke()
        color.withAlphaComponent(color.alphaComponent * 0.08).setFill(); ring.fill()

        for tick in 0..<60 {
            let major = tick % 5 == 0
            guard major || radius > 60 else { continue }
            let angle = Double(tick) / 60 * 2 * .pi
            let outer = radius * 0.9, inner = radius * (major ? (tick % 15 == 0 ? 0.74 : 0.79) : 0.86)
            let path = NSBezierPath()
            path.move(to: point(center, angle, inner)); path.line(to: point(center, angle, outer))
            path.lineWidth = max(1, radius * (major ? 0.03 : 0.01)); path.lineCapStyle = .round
            color.withAlphaComponent(color.alphaComponent * (major ? 0.9 : 0.45)).setStroke(); path.stroke()
        }
        func hand(_ fraction: Double, length: CGFloat, width: CGFloat, color: NSColor) {
            let angle = fraction * 2 * .pi
            let path = NSBezierPath()
            path.move(to: point(center, angle + .pi, radius * 0.08)); path.line(to: point(center, angle, length))
            path.lineWidth = max(1, width); path.lineCapStyle = .round
            color.setStroke(); path.stroke()
        }
        hand(hour / 12, length: radius * 0.5, width: radius * 0.065, color: color)
        hand(minute / 60, length: radius * 0.74, width: radius * 0.04, color: color)
        let accent = NSColor(calibratedRed: 0.34, green: 0.87, blue: 0.79, alpha: color.alphaComponent)
        if seconds { hand(sec / 60, length: radius * 0.82, width: radius * 0.016, color: accent) }
        let dot = radius * 0.05
        (seconds ? accent : color).setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - dot, y: center.y - dot, width: dot * 2, height: dot * 2)).fill()
    }

    private static func point(_ center: NSPoint, _ angle: Double, _ length: CGFloat) -> NSPoint {
        NSPoint(x: center.x + CGFloat(sin(angle)) * length, y: center.y + CGFloat(cos(angle)) * length)
    }
}

/// 5×7 bitmap digits matching the pixel-art scenes.
enum PixelFont {
    private static let glyphs: [Character: [String]] = [
        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
        "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
        "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
        ":": ["0", "0", "1", "0", "1", "0", "0"]
    ]
    /// Width in cells, including one cell of spacing between glyphs.
    static func width(of text: String) -> CGFloat {
        let widths = text.compactMap { glyphs[$0]?.first?.count }
        return CGFloat(widths.reduce(0, +) + max(0, widths.count - 1))
    }
    static func path(for text: String, origin: NSPoint, cell: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        var x = origin.x
        for character in text {
            guard let rows = glyphs[character] else { continue }
            for (rowIndex, row) in rows.enumerated() {
                for (column, bit) in row.enumerated() where bit == "1" {
                    path.appendRect(NSRect(x: x + CGFloat(column) * cell, y: origin.y + CGFloat(6 - rowIndex) * cell,
                        width: cell, height: cell))
                }
            }
            x += CGFloat((rows.first?.count ?? 0) + 1) * cell
        }
        return path
    }
}
