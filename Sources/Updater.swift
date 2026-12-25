import AppKit
import Sparkle

/// In-app updates via Sparkle. The feed URL and public key come from Info.plist
/// (filled in by build.sh from config.sh); UpdateWindow shows the progress.
final class Updater: NSObject {
    static let shared = Updater()

    // Started by start(), not here: on a first run, Sparkle would otherwise ask
    // "Check for updates automatically?" on top of the welcome window, which
    // asks the same in the user's language.
    private let window = UpdateWindow()
    private lazy var updater = SPUUpdater(hostBundle: .main, applicationBundle: .main,
                                          userDriver: window, delegate: nil)

    /// False when the build has no signing key yet (Sparkle would refuse updates).
    var isConfigured: Bool {
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        return !key.isEmpty
    }

    private var started = false

    func start() {
        guard !started, isConfigured else { return }
        started = true
        do { try updater.start() } catch { NSLog("Updates are off: \(error.localizedDescription)") }
    }

    var automaticallyChecks: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }

    /// After an update the app comes back with only its menu bar icon, so say it worked.
    func showUpdated() { window.showUpdated() }

    @objc func checkForUpdates() {
        start()
        updater.checkForUpdates()
    }
}
