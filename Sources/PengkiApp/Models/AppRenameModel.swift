import Foundation
import Observation
import PengkiKit
import ServiceManagement

/// Gives an updated copy the new name on its file. Sparkle installs an
/// update where the old version was, so a copy updated from DevSweep is
/// still `DevSweep.app`. As it launches, this renames it to `Pengki.app` in
/// the same folder (`DevSweep Dev.app` to `Pengki Dev.app`), and has the
/// renamed copy opened once this one quits, so nobody renames it by hand.
///
/// When it can't, it leaves the app as it is, says nothing, and tries again
/// at the next launch. That covers a folder this person can't write to, a
/// translocated or read-only copy, a `Pengki.app` already there, or a move
/// that fails. It never removes or replaces anything. Settings, the Dock
/// and macOS's permissions follow the bundle id, which doesn't change. If
/// macOS loses Open at login with the old name, the renamed copy turns it
/// back on. When macOS opened the old copy at login, the renamed one opens
/// as it would at login: in the background, with no window.
@MainActor
@Observable
final class AppRenameModel {
    /// Handed to the renamed copy when Open at login was on before the move.
    static let opensAtLoginArgument = "--open-at-login-before-rename"
    /// Handed to the renamed copy when macOS opened the old one at login.
    static let launchedAtLoginArgument = "--launched-at-login-before-rename"

    /// Whether this copy was opened in place of one macOS opened at login,
    /// and so launches as at login.
    let isLaunchAtLogin: Bool
    /// Whether the window stays closed as the app launches: in a copy
    /// opened in place of a launch at login, until launching has finished.
    /// From then on the window opens as usual, as when the Dock icon of an
    /// app with no window open is clicked.
    private(set) var keepsWindowClosed: Bool

    private let bundle: any AppBundleMoving
    private let loginItem: any LoginItemRegistering
    private let arguments: [String]
    private let formerName: String
    private let name: String

    /// - Parameters:
    ///   - arguments: the ones this copy was opened with.
    ///   - formerName: the file's name before the rename, without `.app`.
    ///   - name: the name it takes.
    init(
        bundle: any AppBundleMoving,
        loginItem: any LoginItemRegistering,
        arguments: [String],
        formerName: String = BuildIdentity.current.formerAppName,
        name: String = BuildIdentity.current.appName,
    ) {
        self.bundle = bundle
        self.loginItem = loginItem
        self.arguments = arguments
        self.formerName = formerName
        self.name = name
        let atLogin = arguments.contains(Self.launchedAtLoginArgument)
        self.isLaunchAtLogin = atLogin
        self.keepsWindowClosed = atLogin
    }

    /// Renames this copy and has the renamed one opened once it quits: true
    /// when this copy should quit now. `atLogin` says macOS opened this copy
    /// at login, so the renamed one opens in the background and as at login.
    /// When the reopening can't be set up, the file gets its old name back
    /// and this copy carries on.
    func renameAndRelaunch(atLogin: Bool) -> Bool {
        guard let renamed = self.renamedURL else {
            return false
        }

        let url = self.bundle.url
        let opensAtLogin = [.enabled, .requiresApproval].contains(self.loginItem.status)
        do {
            try self.bundle.move(url, to: renamed)
        } catch {
            return false
        }

        let arguments = (opensAtLogin ? [Self.opensAtLoginArgument] : [])
            + (atLogin ? [Self.launchedAtLoginArgument] : [])
        do {
            try self.bundle.relaunch(renamed, arguments: arguments, inBackground: atLogin)
        } catch {
            try? self.bundle.move(renamed, to: url)
            return false
        }

        return true
    }

    /// In the renamed copy: turns Open at login back on when it was on
    /// before the move and macOS no longer has it.
    func restoreLoginItem() {
        guard self.arguments.contains(Self.opensAtLoginArgument),
              ![.enabled, .requiresApproval].contains(self.loginItem.status)
        else {
            return
        }

        try? self.loginItem.register()
    }

    /// Launching finished: the window opens as usual from now on.
    func launchingFinished() {
        self.keepsWindowClosed = false
    }

    /// Where the file goes: beside it, under the new name, when this copy
    /// still has the old one and can take the new one. Nil otherwise.
    private var renamedURL: URL? {
        let url = self.bundle.url
        guard url.lastPathComponent == "\(self.formerName).app" else {
            return nil
        }

        let renamed = url.deletingLastPathComponent().appending(path: "\(self.name).app", directoryHint: .isDirectory)
        guard self.bundle.canRename(url), !self.bundle.exists(renamed) else {
            return nil
        }

        return renamed
    }
}
