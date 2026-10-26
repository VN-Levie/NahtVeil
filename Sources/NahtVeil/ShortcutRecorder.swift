import AppKit
import SwiftUI

struct ShortcutRecorder: NSViewRepresentable {
    @ObservedObject var controller: AppController
    func makeNSView(context: Context) -> ShortcutCaptureButton { ShortcutCaptureButton(frame: .zero) }
    func updateNSView(_ button: ShortcutCaptureButton, context: Context) {
        button.normalTitle = controller.shortcut.displayString
        button.recordingTitle = controller.t("Press shortcut…", "Nhấn tổ hợp phím…")
        button.onBegin = { controller.beginShortcutRecording() }
        button.onEnd = { controller.endShortcutRecording() }
        button.onCapture = { controller.changeShortcut(to: $0) }
        if !controller.recordingShortcut { button.finish() }
        button.refreshTitle()
    }
    static func dismantleNSView(_ button: ShortcutCaptureButton, coordinator: ()) { button.finish() }
}

final class ShortcutCaptureButton: NSButton {
    var normalTitle = ""
    var recordingTitle = ""
    var onBegin: (() -> Bool)?
    var onEnd: (() -> Void)?
    var onCapture: ((VeilShortcut) -> Bool)?
    private var recording = false
    private var resignObserver: NSObjectProtocol?

    override init(frame: NSRect) {
        super.init(frame: frame)
        bezelStyle = .rounded
        font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        target = self; action = #selector(begin)
        setAccessibilityLabel("Keyboard shortcut")
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override var acceptsFirstResponder: Bool { true }
    @objc private func begin() {
        if recording { finish(); return }
        guard onBegin?() == true else { return }
        recording = true
        window?.makeFirstResponder(self)
        refreshTitle()
    }
    func finish() {
        guard recording else { return }
        recording = false; onEnd?(); refreshTitle()
    }
    func refreshTitle() {
        title = recording ? recordingTitle : normalTitle
        setAccessibilityValue(title)
    }
    override func resignFirstResponder() -> Bool { finish(); return super.resignFirstResponder() }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        guard let window else { finish(); return }
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification,
            object: window, queue: .main) { [weak self] _ in self?.finish() }
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard recording, window?.isKeyWindow == true else { return super.performKeyEquivalent(with: event) }
        capture(event); return true
    }
    override func keyDown(with event: NSEvent) {
        if recording { capture(event) } else { super.keyDown(with: event) }
    }
    private func capture(_ event: NSEvent) {
        guard !event.isARepeat else { return }
        if event.keyCode == 53 { finish(); return }
        let candidate = VeilShortcut(keyCode: UInt32(event.keyCode), modifiers: VeilShortcut.carbonModifiers(event.modifierFlags))
        if onCapture?(candidate) == true { finish() }
    }
    deinit { if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) } }
}
