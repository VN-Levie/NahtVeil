import AppKit
import SwiftUI
import QuartzCore
import Carbon
import ServiceManagement
import VeilCore

final class AppController: NSObject, ObservableObject, NSApplicationDelegate {
    @Published var theme: VeilTheme { didSet { savePreferences(); refreshMenu() } }
    @Published var brightness: Double { didSet { savePreferences() } }
    @Published var idleMinutes: Int { didSet { savePreferences(); refreshMenu() } }
    @Published var hideDock: Bool { didSet { savePreferences(); applyDockPolicy() } }
    @Published var language: AppLanguage { didSet { savePreferences(); refreshMenu() } }
    @Published var requireAuthentication: Bool { didSet { savePreferences() } }
    @Published var allowURLCommands: Bool { didSet { savePreferences() } }
    /// An optional show-only URL used by NahtHub. Local senders are not authenticated.
    @Published var allowNahtHub: Bool { didSet { savePreferences() } }
    @Published var touchIDMode: TouchIDActivation { didSet { savePreferences() } }
    @Published var iconStyle: IconStyle { didSet { savePreferences(); applyIcons() } }
    @Published var showClock: Bool { didSet { savePreferences() } }
    @Published var clockStyle: ClockStyle { didSet { savePreferences() } }
    @Published var use24Hour: Bool { didSet { savePreferences() } }
    @Published var showSeconds: Bool { didSet { savePreferences() } }
    @Published var showDate: Bool { didSet { savePreferences() } }
    @Published var dateStyle: DateDisplayStyle { didSet { savePreferences() } }
    @Published var showMessage: Bool { didSet { savePreferences() } }
    @Published var customMessage: String { didSet { savePreferences() } }
    @Published var infoAlignment: InfoAlignment { didSet { savePreferences() } }
    @Published var infoVertical: Double { didSet { savePreferences() } }
    @Published private(set) var shortcut: VeilShortcut
    @Published private(set) var recordingShortcut = false
    @Published private(set) var shortcutError: String?
    @Published private(set) var overlayVisible = false
    @Published private(set) var displayCount = NSScreen.screens.count
    @Published private(set) var errorMessage: String?
    @Published private(set) var loginEnabled = false
    @Published private(set) var loginNeedsApproval = false
    private var updates: AppUpdates?
    var updateRelaunching = false
    @Published private(set) var automaticUpdates = false
    var hasUpdater: Bool { updates != nil }
    var updateAllowed: Bool {
        !overlayVisible && !authenticating && !touchID.active && !sessionBlocked &&
            !displaysSleeping && !recordingShortcut
    }
    func canBeginUpdate() -> Bool { !sessionIsLocked() && updateAllowed }
    @MainActor func checkForUpdates() { updates?.check() }
    @MainActor func setAutomaticUpdates(_ enabled: Bool) {
        guard let updates, canBeginUpdate() else { return }
        updates.automatic = enabled
        automaticUpdates = updates.automatic
    }
    private var ready = false
    private var handledLaunchURL = false
    private var windows: [CoverWindow] = []
    private var settingsWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var idleTimer: Timer?
    private var lastDismissal = ProcessInfo.processInfo.systemUptime
    private var epoch = ProcessInfo.processInfo.systemUptime
    private(set) var sceneTime: TimeInterval = 0
    private var animationTimer: Timer?
    private let frames = SceneFrames()
    private(set) var displaysSleeping = false
    @Published private(set) var previewFPS = 0
    private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    var isAnimating: Bool { animationTimer?.isValid == true }
    private var playbackFPS: Int { sessionBlocked || displaysSleeping ? 0 : (lowPower ? 6 : 12) }
    private var lastReason = "launch"
    private var blockedInputCount = 0
    private var lastObservedIdleSeconds = 0.0
    private var lastDiagnostics = -Double.infinity
    private var diagnosticsPending = false
    private var authenticating = false
    private var authorizedQuit = false
    private let authentication = AuthenticationGate()
    private let touchID = TouchIDGate()
    private var touchIDPanel: TouchIDPanel?
    private var touchIDGeneration: UInt64 = 0
    private var touchIDRetryCount = 0
    private var touchIDState = "off"
    private var hotKeyStatus: OSStatus = -1
    private let hotKeyRegistration = HotKeyRegistration()
    private var hotKeyHandler: EventHandlerRef?
    private var observers: [NSObjectProtocol] = []
    private let awake = AwakeLease()
    private let displayActivity = DisplayActivityMonitor()
    private let sessionActivity: SessionActivityMonitor
    private var sessionBlocked = true
    private var displayLayoutPending = false
    private let preferences = UserDefaults.standard
    private let diagnosticURL: URL

    override convenience init() {
        self.init(sessionActivity: SessionActivityMonitor())
    }
    init(sessionActivity: SessionActivityMonitor, diagnosticURL: URL? = nil) {
        self.sessionActivity = sessionActivity
        self.diagnosticURL = diagnosticURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NahtVeil/state.json")
        let d = UserDefaults.standard
        theme = VeilTheme(rawValue: d.string(forKey: "theme") ?? "meteorShower") ?? .moonPond
        brightness = d.object(forKey: "brightness") == nil ? 0.65 : min(1, max(0.15, d.double(forKey: "brightness")))
        idleMinutes = d.object(forKey: "idleMinutes") == nil ? 5 : max(0, min(120, d.integer(forKey: "idleMinutes")))
        hideDock = d.bool(forKey: "hideDock")
        language = AppLanguage(rawValue: d.string(forKey: "language") ?? "en") ?? .english
        requireAuthentication = d.bool(forKey: "requireAuthentication")
        allowURLCommands = d.bool(forKey: "allowURLCommands")
        allowNahtHub = d.bool(forKey: "allowNahtHub")
        touchIDMode = TouchIDActivation(rawValue: d.string(forKey: "touchIDMode") ?? "")
            ?? (d.object(forKey: "autoTouchID") != nil && !d.bool(forKey: "autoTouchID") ? .shortcutOnly : .interaction)
        iconStyle = IconStyle(rawValue: d.string(forKey: "iconStyle") ?? "portalN") ?? .portalN
        showClock = d.object(forKey: "showClock") == nil ? true : d.bool(forKey: "showClock")
        clockStyle = ClockStyle(rawValue: d.string(forKey: "clockStyle") ?? "") ?? .digital
        use24Hour = d.object(forKey: "use24Hour") == nil ? true : d.bool(forKey: "use24Hour")
        showSeconds = d.bool(forKey: "showSeconds")
        showDate = d.object(forKey: "showDate") == nil ? true : d.bool(forKey: "showDate")
        dateStyle = DateDisplayStyle(rawValue: d.string(forKey: "dateStyle") ?? "") ?? .full
        showMessage = d.bool(forKey: "showMessage")
        customMessage = String((d.string(forKey: "customMessage") ?? "").prefix(InfoOverlayConfig.messageLimit))
        infoAlignment = InfoAlignment(rawValue: d.string(forKey: "infoAlignment") ?? "") ?? .center
        infoVertical = d.object(forKey: "infoVertical") == nil ? InfoOverlayConfig.defaultVertical
            : min(1, max(0, d.double(forKey: "infoVertical")))
        if let data = d.data(forKey: "keyboardShortcut"),
           let saved = try? JSONDecoder().decode(VeilShortcut.self, from: data), saved.isValid {
            shortcut = saved
        } else { shortcut = .legacyDefault }
        super.init()
    }
    func t(_ en: String, _ vi: String) -> String { language.text(en, vi) }
    var infoOverlay: InfoOverlayConfig {
        InfoOverlayConfig(showClock: showClock, clockStyle: clockStyle, use24Hour: use24Hour, showSeconds: showSeconds,
            showDate: showDate, dateStyle: dateStyle, showMessage: showMessage, message: customMessage, language: language,
            alignment: infoAlignment, vertical: infoVertical, bottomReserve: touchIDReserve)
    }
    /// The Touch ID card sits at the bottom of the primary display; keep the clock above it.
    private var touchIDReserve: Double {
        guard requireAuthentication, touchIDMode != .shortcutOnly else { return 0 }
        let height = NSScreen.screens.first?.frame.height ?? 900
        return Double((36 + TouchIDPanel.cardSize.height + 24) / max(1, height))
    }
    /// Cover on the primary display (menu-bar screen). Touch ID, the password sheet and the clock live here.
    var primaryCover: CoverWindow? { windows.first(where: \.isPrimary) ?? windows.first }
    func showsInfo(in window: NSWindow?) -> Bool { window != nil && window === primaryCover }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchEvent = NSAppleEventManager.shared().currentAppleEvent
        let loginLaunch = LaunchContext.isLoginLaunch(launchEvent)
        ready = true
        applyDockPolicy()
        if let icon = Bundle.main.image(forResource: "AppIcon") { NSApp.applicationIconImage = icon }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let image = Bundle.main.image(forResource: "MenuIcon") {
            image.isTemplate = true; image.size = NSSize(width: 18, height: 18); statusItem?.button?.image = image
        } else { statusItem?.button?.image = NSImage(systemSymbolName: "moon.stars", accessibilityDescription: "NahtVeil") }
        statusItem?.button?.toolTip = "NahtVeil · \(shortcut.displayString)"
        applyIcons()
        installHotKey(); refreshMenu(); refreshLogin()
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in self?.screensChanged() })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification,
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.sessionInactive) })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.sessionActive) })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification,
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.willSleep) })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification,
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.didWake) })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification,
            object: nil, queue: .main) { [weak self] _ in self?.setDisplaysSleeping(true) })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification,
            object: nil, queue: .main) { [weak self] _ in self?.setDisplaysSleeping(false) })
        observers.append(NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange,
            object: nil, queue: .main) { [weak self] _ in
                self?.setLowPower(ProcessInfo.processInfo.isLowPowerModeEnabled)
            })
        observers.append(DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.screenLocked) })
        observers.append(DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil, queue: .main) { [weak self] _ in self?.receiveSessionEvent(.screenUnlocked) })
        _ = sessionIsLocked()
        if Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil {
            let updater = AppUpdates(owner: self)
            updates = updater
            automaticUpdates = updater.automatic
            refreshMenu()
        }
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main) { [weak self] _ in
                self?.objectWillChange.send(); self?.refreshMenu(); self?.writeDiagnostics()
            })
        idleTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.checkIdle() }
        idleTimer?.tolerance = 0.15
        RunLoop.main.add(idleTimer!, forMode: .common)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            if !self.handledLaunchURL && !loginLaunch && !CommandLine.arguments.contains("--background") { self.showSettings() }
            self.writeDiagnostics()
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if ready && !overlayVisible { showSettings() }
        return false
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        handledLaunchURL = true
        for url in urls {
            guard let command = URLCommand.allowed(url, general: allowURLCommands, remote: allowNahtHub),
                  !sessionIsLocked(), !displaysSleeping, !updateRelaunching else { continue }
            switch command {
            case .toggle:
                let dismiss = overlayVisible
                performAuthorized(force: requireAuthentication) { [weak self] in
                    guard let self, self.overlayVisible == dismiss else { return }
                    dismiss ? self.hideOverlay(reason: "url") : self.showOverlay(reason: "url")
                }
            case .show: performAuthorized(force: requireAuthentication) { [weak self] in self?.showOverlay(reason: "url") }
            case .remoteShow: showOverlay(reason: "nahthub")
            case .hide: requestDismiss(reason: "url")
            case .settings: showSettings()
            }
        }
        application.reply(toOpenOrPrint: .success)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func installHotKey() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            let controller = Unmanaged<AppController>.fromOpaque(context).takeUnretainedValue()
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                id.signature == HotKeyRegistration.signature, id.id == controller.hotKeyRegistration.eventID else {
                return OSStatus(eventNotHandledErr)
            }
            if controller.recordingShortcut { controller.endShortcutRecording() }
            else { controller.toggleOverlay() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &hotKeyHandler)
        hotKeyStatus = result == noErr ? hotKeyRegistration.replace(with: shortcut) : result
        if hotKeyStatus != noErr {
            shortcutError = t("\(shortcut.displayString) is unavailable. Choose another shortcut in Settings.", "\(shortcut.displayString) không khả dụng. Chọn phím khác trong Cài đặt.")
        }
    }
    func beginShortcutRecording() -> Bool {
        guard !overlayVisible, !authenticating else { return false }
        shortcutError = nil; recordingShortcut = true; return true
    }
    func endShortcutRecording() { recordingShortcut = false; shortcutError = nil }
    @discardableResult func changeShortcut(to candidate: VeilShortcut) -> Bool {
        guard !overlayVisible, !authenticating else { return false }
        guard hotKeyHandler != nil else {
            shortcutError = t("Shortcut handling is unavailable. Restart NahtVeil and try again.", "Chưa thể xử lý phím tắt. Mở lại NahtVeil rồi thử lại.")
            return false
        }
        guard candidate.isValid else {
            shortcutError = t("Include Command, Control or Option with a letter, number or function key.", "Dùng Command, Control hoặc Option cùng phím chữ, số hay phím chức năng.")
            return false
        }
        let result = hotKeyRegistration.replace(with: candidate)
        guard result == noErr else {
            shortcutError = hotKeyRegistration.shortcut == nil
                ? t("\(candidate.displayString) is unavailable. Try another shortcut.", "\(candidate.displayString) không khả dụng. Thử tổ hợp khác.")
                : t("\(candidate.displayString) is unavailable. \(shortcut.displayString) remains active.", "\(candidate.displayString) không khả dụng. \(shortcut.displayString) vẫn hoạt động.")
            return false
        }
        shortcut = candidate; hotKeyStatus = noErr; shortcutError = nil; recordingShortcut = false
        savePreferences(); refreshMenu(); return true
    }
    @objc func toggleOverlay() {
        overlayVisible ? requestDismiss(reason: "hotkey-or-menu") : showOverlay(reason: "hotkey-or-menu")
    }
    private func requestDismiss(reason: String) {
        performAuthorized { [weak self] in self?.hideOverlay(reason: reason) }
    }
    private func performAuthorized(force: Bool = false, action: @escaping () -> Void) {
        guard !sessionIsLocked() else { return }
        guard force || (overlayVisible && requireAuthentication) else { action(); return }
        guard !authenticating else { return }
        stopTouchID()
        if windows.isEmpty && settingsWindow == nil { showSettingsWindow() }
        guard let presentationWindow = primaryCover ?? settingsWindow else { return }
        authenticating = true; errorMessage = nil; lastReason = "authentication-pending"; writeDiagnostics()
        // Keep every cover at statusBar + 1; macOS presents authentication in the selected cover.
        NSApp.activate(ignoringOtherApps: true)
        presentationWindow.makeKeyAndOrderFront(nil)
        authentication.authenticate(in: presentationWindow,
            reason: t("Allow access to your desktop behind NahtVeil.", "Cho phép truy cập màn hình phía sau NahtVeil.")) { [weak self] success, message in
                guard let self else { return }
                self.authenticating = false
                guard !self.sessionIsLocked() else { return }
                if success { self.lastReason = "authentication-approved"; action() }
                else {
                    self.lastReason = "authentication-cancelled"
                    if let message { self.errorMessage = message }
                    if self.overlayVisible { self.focusPrimaryCover(); self.prepareTouchID() }
                }
                self.writeDiagnostics()
            }
    }
    func showOverlay(reason: String = "preview") {
        guard !overlayVisible, !displaysSleeping, !updateRelaunching, !sessionIsLocked() else { return }
        endShortcutRecording()
        overlayVisible = true; lastReason = reason; epoch = ProcessInfo.processInfo.systemUptime; sceneTime = 0
        settingsWindow?.orderOut(nil)
        if !awake.acquire() {
            awake.release(); overlayVisible = false
            errorMessage = t("Could not keep the display awake. The veil has not been started.", "Không thể giữ màn hình thức. Lớp phủ chưa được bật.")
            showSettingsWindow(); writeDiagnostics(); return
        }
        makeWindows()
        guard overlayVisible, !windows.isEmpty else { return }
        prepareTouchID()
        syncPlayback()
        refreshMenu(); writeDiagnostics()
    }
    func hideOverlay(reason: String = "escape") {
        stopTouchID()
        authenticating = false; authentication.cancel()
        guard overlayVisible else { return }
        overlayVisible = false; lastDismissal = ProcessInfo.processInfo.systemUptime; lastReason = reason
        syncPlayback()
        destroyWindows(); awake.release(); refreshMenu(); writeDiagnostics()
        NSApp.hide(nil)
    }
    private func makeWindows() {
        let screens = NSScreen.screens
        guard let first = screens.first else { hideOverlay(reason: "no-displays"); return }
        let world = DisplayLayout.union(of: screens.map(\.frame)) ?? first.frame
        displayCount = screens.count
        let firstFrame = frames.frame(theme: theme, brightness: brightness, world: world.size, time: sceneTime)
        let date = Date()
        for (index, screen) in screens.enumerated() {
            let w = CoverWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.controller = self; w.isPrimary = index == 0; w.title = "NahtVeil · Display \(index + 1)"
            w.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            w.isOpaque = true; w.backgroundColor = .black; w.hasShadow = false
            w.hidesOnDeactivate = false; w.isReleasedWhenClosed = false; w.ignoresMouseEvents = false
            let view = CoverView(display: screen.frame, world: world, controller: self)
            w.contentView = view
            if let firstFrame {
                view.present(firstFrame, info: index == 0 ? infoOverlay : nil, brightness: brightness, date: date)
            }
            w.setFrame(screen.frame, display: true); windows.append(w); w.orderFrontRegardless()
        }
        focusPrimaryCover()
    }
    /// Keeps keyboard focus on the primary cover so Touch ID never moves to whichever display was clicked.
    private func focusPrimaryCover() {
        guard let cover = primaryCover else { return }
        if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
        if !cover.isKeyWindow { cover.makeKey() }
        if cover.firstResponder !== cover.contentView { cover.makeFirstResponder(cover.contentView) }
    }
    private func destroyWindows() {
        for w in windows { w.orderOut(nil); w.close() }
        windows.removeAll()
    }
    private func mountTouchIDPanel() -> TouchIDPanel? {
        guard let cover = primaryCover, let content = cover.contentView else { return nil }
        let panel = TouchIDPanel(controller: self)
        panel.frame.origin = NSPoint(x: max(12, (content.bounds.width - panel.frame.width) / 2), y: 36)
        content.addSubview(panel); panel.layoutSubtreeIfNeeded(); touchIDPanel = panel
        return panel
    }
    private func prepareTouchID() {
        guard !sessionBlocked else { return }
        if touchIDMode.armsOnShow { startTouchID(); return }
        stopTouchID()
        guard overlayVisible, requireAuthentication, touchIDMode == .interaction, !authenticating,
              let panel = mountTouchIDPanel() else { return }
        panel.setPresentation(.standby, text: t("Click or press a key, then touch the sensor", "Click hoặc gõ phím, rồi chạm cảm biến"))
        touchIDState = "standby"; writeDiagnostics()
    }
    private func startTouchID(resetRetries: Bool = true) {
        stopTouchID()
        if resetRetries { touchIDRetryCount = 0 }
        guard !sessionBlocked, overlayVisible, requireAuthentication, touchIDMode != .shortcutOnly, !authenticating,
              let panel = mountTouchIDPanel() else { return }
        touchIDState = "waiting"
        panel.setPresentation(.waiting, text: t("Touch the Touch ID sensor", "Chạm cảm biến Touch ID"))
        let request = touchIDGeneration
        touchID.start(in: panel.host, reason: t("Unlock NahtVeil", "Mở khóa NahtVeil")) { [weak self] result in
            guard let self, self.touchIDGeneration == request, self.overlayVisible, !self.authenticating,
                  !self.sessionIsLocked() else { return }
            switch result {
            case .authenticated:
                self.hideOverlay(reason: "touch-id")
            case .unavailable:
                self.touchIDState = "unavailable"
                self.touchIDPanel?.setPresentation(.paused, text: self.t("Use \(self.shortcut.displayString) or Esc to unlock", "Dùng \(self.shortcut.displayString) hoặc Esc để mở khóa"))
            case .cancelled:
                self.touchIDState = "cancelled"
                self.touchIDPanel?.setPresentation(.paused, text: self.t("Use \(self.shortcut.displayString) or Esc to unlock", "Dùng \(self.shortcut.displayString) hoặc Esc để mở khóa"))
            case .interrupted:
                self.touchIDState = "interrupted"
                self.touchIDPanel?.setPresentation(.paused, text: self.t("Touch ID paused · use \(self.shortcut.displayString)", "Touch ID tạm dừng · dùng \(self.shortcut.displayString)"))
                if self.touchIDRetryCount < 3 {
                    self.touchIDRetryCount += 1
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                        guard let self, self.touchIDGeneration == request, self.overlayVisible,
                              !self.authenticating, NSApp.isActive else { return }
                        self.startTouchID(resetRetries: false)
                    }
                }
            }
            self.writeDiagnostics()
        }
        writeDiagnostics()
    }
    private func stopTouchID() {
        touchIDGeneration &+= 1; touchID.cancel()
        touchIDPanel?.removeFromSuperview(); touchIDPanel = nil; touchIDState = "off"
    }
    func setDisplaysSleeping(_ sleeping: Bool) {
        guard displaysSleeping != sleeping else { return }
        displaysSleeping = sleeping
        if !sleeping, !sessionIsLocked(), rebuildDisplayLayoutIfNeeded() { prepareTouchID() }
        syncPlayback()
    }

    func setLowPower(_ enabled: Bool) {
        guard lowPower != enabled else { return }
        lowPower = enabled
        syncPlayback()
    }

    /// Never schedule a second timer on repeated visibility or power events.
    /// A blocked session retains the last presented image without rendering.
    private func syncPlayback() {
        let rate = playbackFPS
        let previewRate = overlayVisible ? 0 : rate
        if previewFPS != previewRate { previewFPS = previewRate }
        guard rate > 0, overlayVisible, !windows.isEmpty else {
            animationTimer?.invalidate()
            animationTimer = nil
            frames.reset()
            return
        }
        let interval = 1 / Double(rate)
        guard animationTimer?.timeInterval != interval else { return }
        animationTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.presentFrame()
        }
        timer.tolerance = interval * 0.06
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func presentFrame() {
        guard overlayVisible, playbackFPS > 0, let view = primaryCover?.contentView as? CoverView else { return }
        sceneTime = ProcessInfo.processInfo.systemUptime - epoch
        touchIDPanel?.updateAnimation(time: sceneTime)
        guard let frame = frames.frame(theme: theme, brightness: brightness, world: view.worldFrame.size, time: sceneTime) else { return }
        let date = Date()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for window in windows {
            (window.contentView as? CoverView)?.present(frame, info: window.isPrimary ? infoOverlay : nil,
                                                       brightness: brightness, date: date)
        }
    }

    func screensChanged() {
        displayCount = NSScreen.screens.count
        displayLayoutPending = true
        guard !sessionIsLocked() else { writeDiagnostics(); return }
        if rebuildDisplayLayoutIfNeeded() { prepareTouchID() }
        writeDiagnostics()
    }
    @discardableResult private func rebuildDisplayLayoutIfNeeded() -> Bool {
        guard displayLayoutPending, !displaysSleeping else { return false }
        displayLayoutPending = false
        stopTouchID()
        if authenticating {
            authenticating = false; authentication.cancel()
            lastReason = "display-change-cancelled-authentication"
        }
        if overlayVisible {
            destroyWindows()
            makeWindows()
            syncPlayback()
        }
        return true
    }
    func handleCoverKey(_ event: NSEvent) {
        if event.keyCode == 53 || shortcut.matches(event) {
            requestDismiss(reason: "escape-or-shortcut")
        } else { recordBlockedInput() }
    }
    func recordBlockedInput() {
        guard !sessionIsLocked() else { return }
        blockedInputCount += 1
        if overlayVisible && !authenticating { focusPrimaryCover() }
        if touchIDMode.armsOnCoverInteraction && !touchID.active && !authenticating &&
            ["standby", "cancelled", "interrupted"].contains(touchIDState) { startTouchID() }
        guard !diagnosticsPending else { return }
        diagnosticsPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.diagnosticsPending = false; self?.writeDiagnostics()
        }
    }
    func receiveSessionEvent(_ event: SessionActivityMonitor.Event) {
        sessionActivity.receive(event)
        _ = sessionIsLocked()
        writeDiagnostics()
    }
    private func sessionIsLocked() -> Bool {
        let blocked = sessionActivity.refresh()
        if blocked != sessionBlocked {
            sessionBlocked = blocked
            if blocked {
                // Preserve the existing cover. Only stop work that must not run
                // behind the macOS lock screen, including pending unlock callbacks.
                stopTouchID(); authenticating = false; authentication.cancel(); awake.release()
            } else {
                lastDismissal = ProcessInfo.processInfo.systemUptime
                rebuildDisplayLayoutIfNeeded()
                if overlayVisible {
                    if !awake.acquire() { awake.release() }
                    prepareTouchID()
                }
            }
            syncPlayback()
        }
        return blocked
    }
    private func checkIdle() {
        let now = ProcessInfo.processInfo.systemUptime
        let wasBlocked = sessionBlocked
        let locked = sessionIsLocked()
        if wasBlocked != locked { writeDiagnostics() }
        let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: UInt32.max)!)
        lastObservedIdleSeconds = idle.isFinite ? max(0, min(86400, idle)) : 0
        // AwakeLease belongs to the visible veil; do not mistake it for video playback.
        if !overlayVisible && !locked && idleMinutes > 0 { displayActivity.poll(now: now) }
        // State changes are published immediately. NahtHub reads state on
        // demand; idle seconds only need an occasional diagnostic refresh.
        if now - lastDiagnostics >= 30 { writeDiagnostics() }
        if !recordingShortcut && IdlePolicy.shouldActivate(idleSeconds: idle, now: now, delayMinutes: idleMinutes,
            visible: overlayVisible, sessionLocked: locked, lastDismissal: lastDismissal,
            displayInUse: displayActivity.displayInUse != false,
            lastDisplayActivity: displayActivity.lastActivity) {
            showOverlay(reason: "idle")
        }
    }
    private func savePreferences() {
        guard ready else { return }
        preferences.set(theme.rawValue, forKey: "theme"); preferences.set(brightness, forKey: "brightness")
        preferences.set(idleMinutes, forKey: "idleMinutes"); preferences.set(hideDock, forKey: "hideDock")
        preferences.set(language.rawValue, forKey: "language"); writeDiagnostics()
        preferences.set(requireAuthentication, forKey: "requireAuthentication")
        preferences.set(allowURLCommands, forKey: "allowURLCommands")
        preferences.set(allowNahtHub, forKey: "allowNahtHub")
        preferences.set(touchIDMode.rawValue, forKey: "touchIDMode")
        preferences.set(iconStyle.rawValue, forKey: "iconStyle")
        preferences.set(showClock, forKey: "showClock"); preferences.set(clockStyle.rawValue, forKey: "clockStyle")
        preferences.set(use24Hour, forKey: "use24Hour"); preferences.set(showSeconds, forKey: "showSeconds")
        preferences.set(showDate, forKey: "showDate"); preferences.set(dateStyle.rawValue, forKey: "dateStyle")
        preferences.set(showMessage, forKey: "showMessage"); preferences.set(customMessage, forKey: "customMessage")
        preferences.set(infoAlignment.rawValue, forKey: "infoAlignment"); preferences.set(infoVertical, forKey: "infoVertical")
        if let data = try? JSONEncoder().encode(shortcut) { preferences.set(data, forKey: "keyboardShortcut") }
    }
    /// Info.plist sets LSUIElement, so launch starts without a Dock tile; only "show in Dock" needs a switch.
    private func applyDockPolicy() {
        guard ready else { return }
        NSApp.setActivationPolicy(hideDock ? .accessory : .regular)
    }
    func iconImage(_ style: IconStyle) -> NSImage? {
        guard let url = Bundle.main.url(forResource: style.rawValue, withExtension: "icns", subdirectory: "Variants") else { return Bundle.main.image(forResource: "AppIcon") }
        return NSImage(contentsOf: url)
    }
    private func applyIcons() {
        guard ready else { return }
        NSApp.applicationIconImage = iconImage(iconStyle)
        if let url = Bundle.main.url(forResource: iconStyle.rawValue + "-MenuIcon", withExtension: "png", subdirectory: "Variants"),
           let image = NSImage(contentsOf: url) {
            if let retinaURL = Bundle.main.url(forResource: iconStyle.rawValue + "-MenuIcon@2x", withExtension: "png", subdirectory: "Variants"),
               let data = try? Data(contentsOf: retinaURL), let rep = NSBitmapImageRep(data: data) {
                rep.size = NSSize(width: 18, height: 18); image.addRepresentation(rep)
            }
            image.isTemplate = true; image.size = NSSize(width: 18, height: 18); statusItem?.button?.image = image
        }
    }
    @objc func showSettings() {
        if overlayVisible {
            performAuthorized { [weak self] in self?.hideOverlay(reason: "settings"); self?.showSettingsWindow() }
        } else { showSettingsWindow() }
    }
    private func showSettingsWindow() {
        lastDismissal = ProcessInfo.processInfo.systemUptime
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 940, height: 760),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = "NahtVeil"; w.minSize = NSSize(width: 840, height: 680); w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(controller: self))
            w.center(); settingsWindow = w
        }
        settingsWindow?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    func setLoginEnabled(_ enabled: Bool) {
        do { if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { errorMessage = error.localizedDescription }
        refreshLogin()
    }
    private func refreshLogin() {
        loginEnabled = [.enabled, .requiresApproval].contains(SMAppService.mainApp.status)
        loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval
    }
    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
    private func refreshMenu() {
        guard ready else { return }
        statusItem?.button?.toolTip = "NahtVeil · \(shortcut.displayString)"
        let menu = NSMenu()
        let toggle = NSMenuItem(title: overlayVisible ? t("Hide Veil", "Tắt lớp phủ") : t("Show Veil", "Bật lớp phủ"),
            action: #selector(toggleOverlay), keyEquivalent: shortcut.menuKeyEquivalent)
        toggle.target = self; toggle.keyEquivalentModifierMask = shortcut.modifierFlags; menu.addItem(toggle)
        let themes = NSMenuItem(title: t("Scene", "Kiểu hiển thị"), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for item in VeilTheme.allCases {
            let entry = NSMenuItem(title: language.themeName(item), action: #selector(selectScene(_:)), keyEquivalent: "")
            entry.target = self; entry.representedObject = item.rawValue; entry.state = item == theme ? .on : .off
            sub.addItem(entry)
        }
        themes.submenu = sub; menu.addItem(themes)
        menu.addItem(NSMenuItem.separator())
        let settings = NSMenuItem(title: t("Settings…", "Cài đặt…"), action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self; menu.addItem(settings)
        MainActor.assumeIsolated { updates?.addCommands(to: menu) }
        menu.addItem(.separator())
        let quit = NSMenuItem(title: t("Quit NahtVeil", "Thoát NahtVeil"), action: #selector(quit), keyEquivalent: "q")
        quit.target = self; menu.addItem(quit)
        statusItem?.menu = menu
        let root = NSMenu(); let appItem = NSMenuItem(); appItem.submenu = menu.copy() as? NSMenu
        root.addItem(appItem); NSApp.mainMenu = root
    }
    @objc private func selectScene(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let value = VeilTheme(rawValue: raw) { theme = value; refreshMenu() }
    }
    @objc private func quit() {
        performAuthorized { [weak self] in
            self?.authorizedQuit = true; self?.hideOverlay(reason: "quit"); NSApp.terminate(nil)
        }
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if LaunchContext.isSystemTermination(NSAppleEventManager.shared().currentAppleEvent) {
            authorizedQuit = true; hideOverlay(reason: "system-termination"); return .terminateNow
        }
        if updateRelaunching && !canBeginUpdate() {
            // A lock or display sleep can arrive after Sparkle's last check.
            // Resume normal overlay behavior even if no abort callback follows.
            updateRelaunching = false
            return .terminateCancel
        }
        if authorizedQuit || !overlayVisible || !requireAuthentication { return .terminateNow }
        if authenticating { return .terminateCancel }
        // Handle Dock Quit and ordinary system termination requests through the same gate.
        performAuthorized { [weak self] in
            self?.authorizedQuit = true; self?.hideOverlay(reason: "quit"); NSApp.terminate(nil)
        }
        return .terminateCancel
    }
    func writeDiagnostics() {
        lastDiagnostics = ProcessInfo.processInfo.systemUptime
        let frames = NSScreen.screens.map { ["x": $0.frame.minX, "y": $0.frame.minY, "width": $0.frame.width, "height": $0.frame.height] }
        let state: [String: Any] = ["overlayVisible": overlayVisible, "theme": theme.rawValue,
            "windowCount": windows.count, "displayFrames": frames, "powerAssertions": awake.ids.count,
            "blockedInputCount": blockedInputCount, "hotKeyStatus": hotKeyStatus,
            "keyboardShortcut": shortcut.displayString, "recordingShortcut": recordingShortcut,
            "idleMinutes": idleMinutes, "language": language.rawValue, "hideDock": hideDock,
            "requireAuthentication": requireAuthentication, "authenticating": authenticating,
            "allowNahtHub": allowNahtHub,
            "touchIDMode": touchIDMode.rawValue,
            "showClock": showClock, "clockStyle": clockStyle.rawValue, "showDate": showDate, "showMessage": showMessage, "touchIDState": touchIDState, "touchIDActive": touchID.active,
            "observedIdleSeconds": lastObservedIdleSeconds,
            "displaySleepPrevention": displayActivity.displayInUse.map { $0 ? "active" : "inactive" } ?? "unknown",
            "sessionBlocksActivation": sessionBlocked,
            "lastReason": lastReason, "updatedAt": ISO8601DateFormatter().string(from: Date())]
        do {
            try FileManager.default.createDirectory(at: diagnosticURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: state, options: [.prettyPrinted, .sortedKeys]).write(to: diagnosticURL, options: .atomic)
        } catch { /* Diagnostics must never interrupt the overlay. */ }
    }
    func applicationWillTerminate(_ notification: Notification) {
        stopTouchID()
        authenticating = false; authentication.cancel()
        idleTimer?.invalidate(); overlayVisible = false; syncPlayback(); destroyWindows(); awake.release(); writeDiagnostics()
        hotKeyRegistration.unregister(); if let hotKeyHandler { RemoveEventHandler(hotKeyHandler) }
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }
}
