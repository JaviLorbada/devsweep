import Foundation
import PengkiKit
@testable import PengkiApp

/// A fake Mac for one app test: a home of its own in a temp folder, the
/// preferences in memory, and macOS as the app's seams show it: the Dock, the
/// app itself, Login Items, the browser, Notification Center and Spaces. The models
/// built on it have none of the tools, so nothing outside the temp folder runs.
/// The app's own file is called Pengki.app unless a test names it
/// otherwise, so launching renames nothing.
@MainActor
struct FakeApp {
    let home: TemporaryHome
    let bundle: FakeAppBundle
    let storage = InMemoryPreferencesStore()
    let dockIcon = FakeDockIcon()
    let activator = FakeActivator()
    let loginItem = FakeLoginItem()
    let links = RecordingLinkOpener()
    let notifier = RecordingPoster()
    let spaces = FakeActiveSpace()
    private let arguments: [String]

    /// - Parameter arguments: the ones the app was opened with.
    init(bundleName: String = "Pengki.app", arguments: [String] = []) {
        let home = TemporaryHome()
        self.home = home
        self.bundle = FakeAppBundle(url: URL(fileURLWithPath: "\(home.root)/Applications/\(bundleName)"))
        self.arguments = arguments
    }

    /// The environment the app's tests scan in: everything inside the fake
    /// home, so no test measures the Xcodes in the Mac's own /Applications.
    /// On a CI runner with several, that made scans take minutes and tests
    /// time out.
    func environment(projectFolders: String = "") -> [String: String] {
        [
            "HOME": self.home.path,
            "PENGKI_PROJECT_DIRS": projectFolders,
            "PENGKI_APPLICATIONS_DIRS": self.home.path + "/Applications",
        ]
    }

    /// Writes `kilobytes` into `folder`, a path inside the home, and returns
    /// the folder's full path.
    @discardableResult
    func write(_ kilobytes: Int, to folder: String) -> String {
        let path = "\(self.home.path)/\(folder)"
        FileManager.default.makeFolder(path)
        FileManager.default.createFile(atPath: "\(path)/blob", contents: Data(count: kilobytes * 1024))
        return path
    }

    /// Four items of different sizes: npm's cache the smallest.
    func writeFourItems() {
        self.write(256, to: "Library/Developer/Xcode/DerivedData/Atlas-abc")
        self.write(192, to: "Library/Caches/org.swift.swiftpm")
        self.write(128, to: "Library/Caches/CocoaPods")
        self.write(16, to: ".npm/_cacache")
    }

    /// A scan on its own. Its last scan is kept in memory unless `store` is
    /// nil, which keeps it in the home's own file.
    func scanModel(
        store: (any ScanMemoryStore)? = InMemoryScanStore(),
        preferences: Preferences = Preferences(storage: InMemoryPreferencesStore()),
    ) -> ScanModel {
        ScanModel(
            environment: self.environment(),
            store: store,
            preferences: preferences,
            dependencies: Dependencies(tools: .unavailable),
        )
    }

    /// The whole app on the empty home, never scanned, holding the given
    /// extras: what the views and the menus read. It updates itself only with
    /// the updater it is handed.
    func app(extras: Extras? = nil, updater: (any AppUpdating)? = nil) -> AppCoordinator {
        let app = self.coordinator(updater: updater)
        app.scan.showListings(extras: extras, android: nil)
        return app
    }

    /// The whole app with its Trash a folder in the temp folder and its Xcode
    /// and Simulator `apps`, scanned once.
    func scannedApp(
        apps: FakeDeveloperApps = FakeDeveloperApps(),
        projectFolders: String = "",
        files: (any FileSystemAccess)? = nil,
    ) async -> AppCoordinator {
        var tools = Tools.unavailable
        tools.trash = FolderTrash(folder: "\(self.home.root)/Trash")
        tools.runningApps = apps
        let app = self.coordinator(
            projectFolders: projectFolders,
            dependencies: files.map { Dependencies(tools: tools, files: $0) } ?? Dependencies(tools: tools),
            quitter: apps,
        )
        await app.scan.scanAndWait()
        return app
    }

    /// The whole app, never scanned; its last scan is kept in the home's own
    /// file.
    func scanningApp() -> AppCoordinator {
        self.coordinator(store: nil)
    }

    private func coordinator(
        store: (any ScanMemoryStore)? = InMemoryScanStore(),
        projectFolders: String = "",
        updater: (any AppUpdating)? = nil,
        dependencies: Dependencies = Dependencies(tools: .unavailable),
        quitter: (any AppQuitting)? = nil,
    ) -> AppCoordinator {
        AppCoordinator(
            environment: self.environment(projectFolders: projectFolders),
            store: store,
            preferences: Preferences(storage: self.storage),
            notifier: self.notifier,
            updater: updater,
            dependencies: dependencies,
            quitter: quitter,
            links: self.links,
            dockIcon: self.dockIcon,
            activator: self.activator,
            loginItem: self.loginItem,
            bundle: self.bundle,
            spaces: self.spaces,
            arguments: self.arguments,
        )
    }
}
