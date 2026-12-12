import DevSweepKit
import Foundation
import Testing
@testable import DevSweepApp

/// The coordinator builds the real models and wires one's events to the
/// others, so its tests build the whole app on a fake home and check that
/// wiring. Each model's own behaviour is tested in its own file, with fakes.
@MainActor
@Suite("Coordinator")
struct AppCoordinatorTests {
    @Test
    func `a finished scan ticks the three biggest and selects the biggest`() async {
        let home = TemporaryHome()
        writeFourItems(in: home)
        let app = await scannedApp(home: home)
        #expect(app.scan.tally.live.count == 4)
        #expect(app.marks.marked == [.derivedData, .swiftpmCache, .toolCaches])
        #expect(app.overview.selection == .derivedData)
    }

    @Test
    func `a new scan starts with nothing ticked`() async {
        let home = TemporaryHome()
        writeFourItems(in: home)
        let app = await scannedApp(home: home)
        app.marks.markAll()
        app.scan.scan()
        #expect(app.marks.marked.isEmpty)
        app.scan.stopScan()
    }

    @Test
    func `cleaning starts out the way the preferences say`() {
        let storage = InMemoryPreferencesStore()
        storage.set(false, forKey: Preferences.Key.moveToTrash)
        let home = TemporaryHome()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: storage),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
        )
        #expect(!app.cleaning.moveToTrash)
    }

    @Test
    func `the app updates itself only with the updater it is handed, and a test's never checks`() {
        let home = TemporaryHome()
        #expect(!scanningApp(home: home).updates.isAvailable)

        let updater = FakeUpdater()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            updater: updater,
            dependencies: Dependencies(tools: .unavailable),
        )
        #expect(app.updates.isAvailable)
        app.updates.checkForUpdates()
        #expect(updater.checks == 1)
    }

    @Test
    func `the Dock icon follows the windows and the preferences, through the Dock it is handed`() {
        let storage = InMemoryPreferencesStore()
        storage.set(false, forKey: Preferences.Key.showInDock)
        let home = TemporaryHome()
        let dockIcon = FakeDockIcon()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: storage),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
            dockIcon: dockIcon,
        )
        app.dock.opened(.main)
        app.dock.closed(.main)
        #expect(dockIcon.changes == [false])
    }

    @Test
    func `Settings turns Open at login on through the login item it is handed`() {
        let home = TemporaryHome()
        let loginItem = FakeLoginItem()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
            loginItem: loginItem,
        )
        app.settings.setOpensAtLogin(true)
        #expect(loginItem.asked == [true])
        #expect(app.settings.opensAtLogin)
    }

    @Test
    func `a launch the person started brings the app to the front, in the Dock`() {
        let home = TemporaryHome()
        let dockIcon = FakeDockIcon()
        let activator = FakeActivator()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
            dockIcon: dockIcon,
            activator: activator,
        )
        app.launched(atLogin: false)
        #expect(dockIcon.changes == [true])
        #expect(activator.activations == 1)
    }

    @Test
    func `a launch at login leaves the front to the app in use, and the Dock with Show in Dock off`() {
        let storage = InMemoryPreferencesStore()
        storage.set(false, forKey: Preferences.Key.showInDock)
        let home = TemporaryHome()
        let dockIcon = FakeDockIcon()
        let activator = FakeActivator()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: storage),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
            dockIcon: dockIcon,
            activator: activator,
        )
        app.launched(atLogin: true)
        #expect(dockIcon.changes == [false])
        #expect(activator.activations == 0)
    }

    @Test
    func `the menu bar panel scans the app's scan, and quits through the activator it is handed`() {
        let home = TemporaryHome()
        let activator = FakeActivator()
        let app = AppCoordinator(
            environment: testEnvironment(home: home),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            notifier: SilentNotificationPoster(),
            dependencies: Dependencies(tools: .unavailable),
            activator: activator,
        )
        app.menuBar.scanNow()
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        app.menuBar.quit()
        #expect(activator.terminated)
    }

    @Test
    func `the daily scan waits while a clean's question is open`() async {
        let home = TemporaryHome()
        write(64, to: "\(home.path)/Library/Developer/Xcode/DerivedData/Atlas-abc")
        let app = await scannedApp(home: home, apps: FakeDeveloperApps(running: [.xcode]))
        await app.cleaning.requestClean([.derivedData])
        #expect(app.cleaning.pendingClean != nil)

        let tomorrow = Date().addingTimeInterval(25 * 3600)
        app.tick(now: tomorrow)
        #expect(!app.scan.isScanning)
        app.cleaning.dismissPendingClean()
        app.tick(now: tomorrow)
        #expect(app.scan.isScanning)
        app.scan.stopScan()
    }

    @Test
    func `A tick a day after the last scan starts the next one, and a small change posts nothing`() async {
        let home = TemporaryHome()
        write(64, to: "\(home.path)/Library/Developer/Xcode/DerivedData/App-abc")
        let poster = RecordingPoster()
        let app = scanningApp(home: home, notifier: poster)
        await app.scan.scanAndWait()
        #expect(!app.scan.isScanning)

        app.tick(now: Date().addingTimeInterval(3600))
        #expect(!app.scan.isScanning)
        app.tick(now: Date().addingTimeInterval(25 * 3600))
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        #expect(poster.posted.withLock { $0 }.isEmpty)
    }
}
