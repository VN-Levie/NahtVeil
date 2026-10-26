import AppKit

/// Pixel Gate surrounds an unmodified, naturally sized system fingerprint.
final class TouchIDArtworkView: NSView {
    var presentation: TouchIDPresentation = .standby { didSet { needsDisplay = true } }
    var time: TimeInterval = 0
    private let idleFingerprint = NSImage(systemSymbolName: "touchid", accessibilityDescription: nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [NSColor(red: 0.68, green: 0.35, blue: 0.46, alpha: 1)]))

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.scaleBy(x: bounds.width / 148, y: bounds.height / 144)
        let active = presentation == .waiting
        let moving = active && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let rose = presentation == .paused
            ? NSColor(red: 0.82, green: 0.57, blue: 0.36, alpha: 1)
            : NSColor(red: 0.77, green: 0.36, blue: 0.48, alpha: 1)
        let pink = NSColor(red: 0.94, green: 0.64, blue: 0.72, alpha: 1)
        let border = NSBezierPath()
        let points: [NSPoint] = [.init(x: 35, y: 16), .init(x: 27, y: 24), .init(x: 27, y: 92),
            .init(x: 35, y: 100), .init(x: 113, y: 100), .init(x: 121, y: 92),
            .init(x: 121, y: 24), .init(x: 113, y: 16)]
        border.move(to: points[0]); points.dropFirst().forEach { border.line(to: $0) }; border.close()
        NSColor(red: 0.12, green: 0.07, blue: 0.10, alpha: 1).setFill(); border.fill()
        rose.withAlphaComponent(active ? 0.60 : 0.40).setStroke()
        border.lineWidth = 1; border.stroke()
        NSColor(red: 0.038, green: 0.040, blue: 0.056, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 56, y: 91, width: 36, height: 31), xRadius: 3, yRadius: 3).fill()

        context.setShouldAntialias(false)
        let rows = ["10001", "11001", "11001", "10101", "10011", "10011", "10001"]
        for (rowIndex, row) in rows.enumerated() {
            for (column, bit) in row.enumerated() where bit == "1" {
                (column < 2 ? pink : rose).setFill()
                NSRect(x: 66.5 + CGFloat(column) * 3, y: 97 + CGFloat(6 - rowIndex) * 3, width: 3, height: 3).fill()
            }
        }
        // These steps indicate a waiting session, not fingerprint-read progress.
        let step = moving ? Int(time * 3) % 8 : 2
        let selected = step < 5 ? step : 8 - step
        for (side, x) in [CGFloat(15), 129].enumerated() {
            for index in 0..<5 {
                let lit = active && index == (side == 0 ? selected : 4 - selected)
                rose.withAlphaComponent(lit ? 0.95 : 0.22).setFill()
                NSRect(x: x, y: 35 + CGFloat(index) * 12, width: 3, height: 3).fill()
            }
        }
        context.setShouldAntialias(true)
        if !active {
            idleFingerprint?.draw(in: NSRect(x: 43, y: 25, width: 62, height: 62), from: .zero,
                operation: .sourceOver, fraction: presentation == .paused ? 0.48 : 0.85)
        }
    }
}
