import Observation

/// Updates, as the app menu, Settings and the menu bar item show them:
/// whether this build updates itself at all, Check for Updates…, the
/// automatic checks, and an update one of them found waiting for the person.
/// Sparkle does the work and keeps the settings; this mirrors them, and
/// follows them when Sparkle's own question changes them.
@MainActor
@Observable
final class UpdatesModel: UpdateChecking {
    /// Whether this build updates itself. A build without a feed, such as a
    /// development build, doesn't, and shows no update controls.
    let isAvailable: Bool
    /// Whether Check for Updates… can start a check now.
    private(set) var canCheck = false
    /// Whether it looks every six hours on its own.
    private(set) var checksAutomatically = false
    /// Whether an update it finds installs without asking. Never without
    /// the automatic checks, which find it.
    private(set) var downloadsAutomatically = false
    /// An update the automatic check found that waits for the person: the menu
    /// bar item shows a dot, and its panel a row that brings it up or, once
    /// it is downloaded, installs it.
    private(set) var waitingUpdate: WaitingUpdate?
    @ObservationIgnored private let updater: (any AppUpdating)?

    /// - Parameters:
    ///   - updater: Sparkle, live; nil in a build without a feed, and in
    ///     tests unless they hand it a fake.
    ///   - preferences: whether the menu bar item shows, the one place an
    ///     update can wait. Without it Sparkle shows the update itself.
    init(updater: (any AppUpdating)?, preferences: Preferences) {
        self.updater = updater
        self.isAvailable = updater != nil
        self.refresh()
        updater?.onChange = { [weak self] in
            self?.refresh()
        }
        updater?.canRemindGently = {
            preferences.showInMenuBar
        }
    }

    /// Looks for an update now, in Sparkle's windows.
    func checkForUpdates() {
        guard self.canCheck else {
            return
        }

        self.updater?.checkForUpdates()
    }

    /// Installs the downloaded update and relaunches the app. Only one that
    /// is ready: Sparkle's window decides what a found one does.
    func installUpdate() {
        guard self.waitingUpdate == .ready else {
            return
        }

        self.updater?.installUpdate()
    }

    /// Turns the automatic check on or off, as the person chose in Settings.
    func setChecksAutomatically(_ checks: Bool) {
        self.updater?.checksAutomatically = checks
        self.refresh()
    }

    /// Turns installing what the automatic check finds on or off.
    func setDownloadsAutomatically(_ downloads: Bool) {
        self.updater?.downloadsAutomatically = downloads
        self.refresh()
    }

    private func refresh() {
        guard let updater = self.updater else {
            return
        }

        self.canCheck = updater.canCheckForUpdates
        self.checksAutomatically = updater.checksAutomatically
        self.downloadsAutomatically = updater.checksAutomatically && updater.downloadsAutomatically
        self.waitingUpdate = updater.waitingUpdate
    }
}
