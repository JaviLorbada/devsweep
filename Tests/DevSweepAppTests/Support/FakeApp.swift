import DevSweepKit
import Foundation
@testable import DevSweepApp

/// A temp home for one test, and the app's models built on it with none of
/// the tools, so nothing outside the temp folder runs.
struct FakeApp {
    let home = TemporaryHome()

    /// The environment the app's tests scan in: everything inside the fake
    /// home, so no test measures the Xcodes in the Mac's own /Applications.
    /// On a CI runner with several, that made scans take minutes and tests
    /// time out.
    func environment(projectFolders: String = "") -> [String: String] {
        [
            "HOME": self.home.path,
            "DEVSWEEP_PROJECT_DIRS": projectFolders,
            "DEVSWEEP_APPLICATIONS_DIRS": self.home.path + "/Applications",
        ]
    }

    /// Writes `kilobytes` into `folder`, a path inside the home, and returns
    /// the folder's full path.
    @discardableResult
    func write(_ kilobytes: Int, to folder: String) -> String {
        let path = "\(self.home.path)/\(folder)"
        must { try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true) }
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
    @MainActor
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
    /// extras: what the views and the menus read.
    @MainActor
    func app(extras: Extras? = nil) -> AppCoordinator {
        let app = AppCoordinator(
            environment: self.environment(),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
        )
        app.scan.showListings(extras: extras, android: nil)
        return app
    }

    /// The whole app with its Trash a folder in the temp folder and its Xcode
    /// and Simulator `apps`, scanned once.
    @MainActor
    func scannedApp(
        apps: FakeDeveloperApps = FakeDeveloperApps(),
        projectFolders: String = "",
        files: (any FileSystemAccess)? = nil,
    ) async -> AppCoordinator {
        var tools = Tools.unavailable
        tools.trash = FolderTrash(folder: "\(self.home.root)/Trash")
        tools.runningApps = apps
        let app = AppCoordinator(
            environment: self.environment(projectFolders: projectFolders),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            dependencies: files.map { Dependencies(tools: tools, files: $0) } ?? Dependencies(tools: tools),
            quitter: apps,
        )
        await app.scan.scanAndWait()
        return app
    }

    /// The whole app, never scanned; its last scan is kept in the home's own
    /// file.
    @MainActor
    func scanningApp(notifier: NotificationPoster = SilentNotificationPoster()) -> AppCoordinator {
        AppCoordinator(
            environment: self.environment(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: notifier,
            dependencies: Dependencies(tools: .unavailable),
        )
    }
}
