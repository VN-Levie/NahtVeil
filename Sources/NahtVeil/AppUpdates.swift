import AppKit
import Sparkle

/// Sparkle never grants permission to dismiss a veil. Re-check at each
/// boundary because the session may lock while an update is downloading.
@MainActor
final class AppUpdates: NSObject, SPUUpdaterDelegate, NSMenuItemValidation {
    private weak var owner: AppController?
    private var controller: SPUStandardUpdaterController!

    init(owner: AppController) {
        self.owner = owner
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    }

    var automatic: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    func addCommands(to menu: NSMenu) {
        guard let owner else { return }
        let checkItem = menu.addItem(withTitle: owner.t("Check for Updates…", "Kiểm tra cập nhật…"),
                                     action: #selector(check), keyEquivalent: "")
        checkItem.target = self
        let toggle = menu.addItem(withTitle: owner.t("Check Automatically", "Tự động kiểm tra cập nhật"),
                                  action: #selector(toggleChecks(_:)), keyEquivalent: "")
        toggle.target = self
        toggle.state = automatic ? .on : .off
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(check) {
            return owner?.updateAllowed == true && controller.updater.canCheckForUpdates
        }
        item.state = automatic ? .on : .off
        return owner?.updateAllowed == true
    }

    @objc func check() {
        guard owner?.canBeginUpdate() == true, controller.updater.canCheckForUpdates else { return }
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    @objc private func toggleChecks(_ sender: NSMenuItem) {
        guard let owner, owner.canBeginUpdate() else { return }
        owner.setAutomaticUpdates(!automatic)
        sender.state = automatic ? .on : .off
    }

    private func requireAvailableSession() throws {
        guard owner?.canBeginUpdate() == true else { throw CocoaError(.userCancelled) }
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        try requireAvailableSession()
    }

    func updater(_ updater: SPUUpdater, shouldProceedWithUpdate updateItem: SUAppcastItem,
                 updateCheck: SPUUpdateCheck) throws {
        try requireAvailableSession()
    }

    func updaterShouldRelaunchApplication(_ updater: SPUUpdater) -> Bool {
        owner?.canBeginUpdate() == true
    }

    func updaterWillRelaunchApplication(_ updater: SPUUpdater) { owner?.updateRelaunching = true }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { owner?.updateRelaunching = false }
}
