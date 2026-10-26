import AppKit

/// Surrounding app-owned explanation; biometric UI inside `host` is supplied by macOS.
final class TouchIDPanel: NSView {
    let host = NSView()
    private let status: NSTextField

    init(controller: AppController) {
        status = NSTextField(labelWithString: controller.t("Touch ID to unlock NahtVeil", "Chạm Touch ID để mở NahtVeil"))
        super.init(frame: NSRect(x: 0, y: 0, width: 340, height: 150))
        wantsLayer = true
        layer?.cornerRadius = 18
        layer?.backgroundColor = NSColor(calibratedWhite: 0.06, alpha: 0.94).cgColor
        layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
        layer?.borderWidth = 1
        appearance = NSAppearance(named: .darkAqua)
        status.font = .systemFont(ofSize: 13, weight: .medium)
        status.alignment = .center
        let fallback = NSButton(title: controller.t("Other unlock options…", "Cách mở khóa khác…"),
            target: controller, action: #selector(AppController.toggleOverlay))
        fallback.bezelStyle = .rounded
        host.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([host.widthAnchor.constraint(equalToConstant: 80), host.heightAnchor.constraint(equalToConstant: 64)])
        let stack = NSStackView(views: [status, host, fallback])
        stack.orientation = .vertical; stack.alignment = .centerX; stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false; addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            status.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -24)
        ])
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    func setStatus(_ text: String) { status.stringValue = text }
}
