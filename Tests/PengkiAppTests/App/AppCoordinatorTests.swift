import Foundation
import PengkiKit
import Synchronization
import Testing
@testable import PengkiApp

/// The coordinator builds the real models and wires one's events to the
/// others, so its tests build the whole app on a fake home and check that
/// wiring. Each model's own behaviour is tested in its own file, with fakes.
@MainActor
@Suite("Coordinator")
struct AppCoordinatorTests {
    @Test
    func `a finished scan ticks the three biggest and selects the biggest`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        #expect(app.scan.tally.live.count == 4)
        #expect(app.marks.marked == [.derivedData, .swiftpmCache, .toolCaches])
        #expect(app.overview.selection == .derivedData)
    }

    @Test
    func `a new scan starts with nothing ticked`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        app.marks.markAll()
        app.scan.scan()
        #expect(app.marks.marked.isEmpty)
        app.scan.stopScan()
    }

    @Test
    func `cleaning starts out the way the preferences say`() {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.moveToTrash)
        #expect(!fake.app().cleaning.moveToTrash)
    }

    @Test
    func `the app updates itself only with the updater it is handed, and a test's never checks`() {
        let fake = FakeApp()
        #expect(!fake.app().updates.isAvailable)

        let updater = FakeUpdater()
        let app = fake.app(updater: updater)
        #expect(app.updates.isAvailable)
        app.updates.checkForUpdates()
        #expect(updater.checks == 1)
    }

    @Test
    func `the Dock icon follows the windows and the preferences, through the Dock it is handed`() {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.showInDock)
        let app = fake.app()
        app.dock.opened(.main)
        app.dock.closed(.main)
        #expect(fake.dockIcon.changes == [false])
    }

    @Test
    func `Settings turns Open at login on through the login item it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        app.settings.setOpensAtLogin(true)
        #expect(fake.loginItem.asked == [true])
        #expect(app.settings.opensAtLogin)
    }

    @Test
    func `a launch the person started brings the app to the front, in the Dock`() {
        let fake = FakeApp()
        fake.app().launched(atLogin: false)
        #expect(fake.dockIcon.changes == [true])
        #expect(fake.activator.activations == 1)
    }

    @Test
    func `a launch at login leaves the front to the app in use, and the Dock with Show in Dock off`() {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.showInDock)
        fake.app().launched(atLogin: true)
        #expect(fake.dockIcon.changes == [false])
        #expect(fake.activator.activations == 0)
    }

    @Test
    func `launching a copy still called DevSweep.app renames it and quits for the renamed one`() {
        let fake = FakeApp(bundleName: "DevSweep.app")
        fake.app().launched(atLogin: false)
        #expect(fake.bundle.relaunches.map(\.url.lastPathComponent) == ["Pengki.app"])
        #expect(fake.activator.terminated)
        #expect(fake.activator.activations == 0)
        #expect(fake.dockIcon.changes.isEmpty)
    }

    @Test
    func `a copy still called DevSweep.app, opened at login, reopens the renamed one in the background`() {
        let fake = FakeApp(bundleName: "DevSweep.app")
        fake.app().launched(atLogin: true)
        #expect(fake.bundle.relaunches.map(\.arguments) == [[AppRenameModel.launchedAtLoginArgument]])
        #expect(fake.bundle.relaunches.map(\.inBackground) == [true])
        #expect(fake.activator.terminated)
    }

    @Test
    func `a copy opened in place of a launch at login launches as at login, then opens its window as usual`() {
        let fake = FakeApp(arguments: [AppRenameModel.launchedAtLoginArgument])
        fake.storage.set(false, forKey: Preferences.Key.showInDock)
        let app = fake.app()
        #expect(!app.opensWindowAtLaunch)
        app.launched(atLogin: false)
        #expect(fake.dockIcon.changes == [false])
        #expect(fake.activator.activations == 0)
        #expect(app.opensWindowAtLaunch)
    }

    @Test
    func `the menu bar panel scans the app's scan, and quits through the activator it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        app.menuBar.scanNow()
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        app.menuBar.quit()
        #expect(fake.activator.terminated)
    }

    @Test
    func `switching Spaces closes the menu bar panel, through the Spaces it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        #expect(app.menuBar.closeRequests == 0)
        fake.spaces.change()
        #expect(app.menuBar.closeRequests == 1)
    }

    @Test
    func `the daily scan waits while a clean's question is open`() async {
        let fake = FakeApp()
        fake.write(64, to: "Library/Developer/Xcode/DerivedData/Atlas-abc")
        let app = await fake.scannedApp(apps: FakeDeveloperApps(running: [.xcode]))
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
        let fake = FakeApp()
        fake.write(64, to: "Library/Developer/Xcode/DerivedData/App-abc")
        let app = fake.scanningApp()
        await app.scan.scanAndWait()
        #expect(!app.scan.isScanning)

        app.tick(now: Date().addingTimeInterval(3600))
        #expect(!app.scan.isScanning)
        app.tick(now: Date().addingTimeInterval(25 * 3600))
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        #expect(fake.notifier.posted.withLock { $0 }.isEmpty)
    }
}
