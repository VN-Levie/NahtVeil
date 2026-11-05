import AppKit

enum TouchIDPresentation {
    case standby, waiting, paused
}

/// App-owned presentation around the unmodified macOS biometric control.
final class TouchIDPanel: NSView {
    static let cardSize = NSSize(width: 248, height: 280)
    let host = NSView()
    private let status: NSTextField
    private let artwork = TouchIDArtworkView(frame: NSRect(x: 0, y: 0, width: 148, height: 144))

    init(controller: AppController) {
        status = NSTextField(wrappingLabelWithString: "")
        super.init(frame: NSRect(origin: .zero, size: Self.cardSize))
        wantsLayer = true
        layer?.cornerRadius = 20
        layer?.backgroundColor = NSColor(red: 0.038, green: 0.040, blue: 0.056, alpha: 0.98).cgColor
        layer?.borderColor = NSColor(red: 0.60, green: 0.57, blue: 0.66, alpha: 0.17).cgColor
        layer?.borderWidth = 1
        appearance = NSAppearance(named: .darkAqua)

        let title = NSTextField(labelWithString: controller.t("Unlock NahtVeil", "Mở khóa NahtVeil"))
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.textColor = NSColor(calibratedWhite: 0.96, alpha: 1)
        status.font = .systemFont(ofSize: 12)
        status.textColor = NSColor(red: 0.62, green: 0.63, blue: 0.68, alpha: 1)
        status.maximumNumberOfLines = 2
        status.alignment = .center
        title.alignment = .center
        let fallback = TouchIDFallbackButton(title: controller.t("Other unlock options", "Cách mở khóa khác"),
            target: controller, action: #selector(AppController.toggleOverlay))
        fallback.font = .systemFont(ofSize: 11, weight: .medium)
        for view in [artwork, host, title, status, fallback] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            artwork.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 50),
            artwork.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -128),
            artwork.widthAnchor.constraint(equalToConstant: 148),
            artwork.heightAnchor.constraint(equalToConstant: 144),
            host.centerXAnchor.constraint(equalTo: centerXAnchor),
            host.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -184),
            host.widthAnchor.constraint(equalToConstant: 80),
            host.heightAnchor.constraint(equalToConstant: 80),
            title.centerXAnchor.constraint(equalTo: centerXAnchor),
            title.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -108),
            title.widthAnchor.constraint(equalToConstant: 216),
            status.centerXAnchor.constraint(equalTo: centerXAnchor),
            status.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -86),
            status.widthAnchor.constraint(equalToConstant: 224),
            fallback.centerXAnchor.constraint(equalTo: centerXAnchor),
            fallback.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -23),
            fallback.heightAnchor.constraint(equalToConstant: 31),
            fallback.widthAnchor.constraint(equalToConstant: 198)
        ])
        setPresentation(.standby, text: controller.t("Click or press a key, then touch the sensor", "Click hoặc gõ phím, rồi chạm cảm biến"))
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }

    func setPresentation(_ state: TouchIDPresentation, text: String) {
        status.stringValue = text
        artwork.presentation = state
        host.isHidden = state != .waiting
    }

    /// Reuses the cover's clock and never starts an authentication session.
    func updateAnimation(time: TimeInterval) {
        artwork.time = time
        if artwork.presentation == .waiting { artwork.needsDisplay = true }
    }
}

/// Standard NSButton behavior/accessibility with a restrained app-owned bezel.
private final class TouchIDFallbackButton: NSButton {
    private var hovered = false
    private var hoverArea: NSTrackingArea?

    override init(frame: NSRect) { super.init(frame: frame); configure() }
    required init?(coder: NSCoder) { super.init(coder: coder); configure() }
    private func configure() {
        isBordered = false
        font = .systemFont(ofSize: 11, weight: .medium)
        alignment = .left
        focusRingType = .exterior
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(area); hoverArea = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 7, yRadius: 7)
        NSColor(red: 0.36, green: 0.18, blue: 0.27, alpha: isHighlighted ? 0.80 : (hovered ? 0.68 : 0.50)).setFill()
        shape.fill()
        NSColor(red: 0.68, green: 0.40, blue: 0.52, alpha: hovered ? 0.25 : 0.04).setStroke()
        shape.lineWidth = 1; shape.stroke()
        let text = title as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor(red: 0.85, green: 0.71, blue: 0.78, alpha: 1)
        ]
        let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
        var centeredAttributes = attributes
        centeredAttributes[.paragraphStyle] = paragraph
        text.draw(in: NSRect(x: 8, y: (bounds.height - 14) / 2, width: bounds.width - 16, height: 16),
                  withAttributes: centeredAttributes)
    }
}
