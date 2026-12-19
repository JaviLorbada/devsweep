import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Menu bar panel")
struct MenuBarViewModelTests {
    @Test
    func `Scan Now starts a scan, and says so while it runs`() {
        let scan = FakeScanning()
        let menuBar = MenuBarViewModel(scan: scan, updates: FakeUpdateChecking(), app: FakeActivator())
        #expect(menuBar.scanTitle == "Scan Now")
        #expect(menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 1)

        scan.isScanning = true
        #expect(menuBar.scanTitle == "Scanning…")
        #expect(!menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 1, "a scan already runs")
    }

    @Test
    func `Scan Now respects the shared scan lock`() {
        let scan = FakeScanning()
        let menuBar = MenuBarViewModel(scan: scan, updates: FakeUpdateChecking(), app: FakeActivator())
        scan.canScanOrStop = false
        #expect(!menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 0)
    }

    @Test
    func `Check for Updates… asks the updates, and waits while a check runs`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        #expect(menuBar.showsCheckForUpdates)
        #expect(menuBar.canCheckForUpdates)
        menuBar.checkForUpdates()
        #expect(updates.checks == 1)
        updates.canCheck = false
        #expect(!menuBar.canCheckForUpdates)
    }

    @Test
    func `a build that doesn't update itself shows no Check for Updates…`() {
        let updates = FakeUpdateChecking()
        updates.isAvailable = false
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        #expect(!menuBar.showsCheckForUpdates)
    }

    @Test
    func `a found update shows a dot and a row that brings up Sparkle's window`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        #expect(!menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == nil)
        #expect(menuBar.glyphLabel == BuildIdentity.current.appName)

        updates.waitingUpdate = .available
        #expect(menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == .available)
        #expect(menuBar.glyphLabel == "\(BuildIdentity.current.appName), update available")
        menuBar.chooseWaitingUpdate()
        #expect(updates.checks == 1, "Sparkle brings the waiting update to the front")
        #expect(updates.installs == 0)
    }

    @Test
    func `a downloaded update keeps the dot, and its row installs it`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        updates.waitingUpdate = .ready
        #expect(menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == .ready)
        menuBar.chooseWaitingUpdate()
        #expect(updates.installs == 1)
        #expect(updates.checks == 0)
    }

    @Test
    func `a change of Space asks the panel to close, each time, as a menu would`() {
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: FakeUpdateChecking(), app: FakeActivator())
        #expect(menuBar.closeRequests == 0)
        menuBar.activeSpaceChanged()
        #expect(menuBar.closeRequests == 1)
        menuBar.activeSpaceChanged()
        #expect(menuBar.closeRequests == 2, "a panel opened again closes on the next change too")
    }

    @Test
    func `opening the window or Settings brings the app to the front, and Quit quits it`() {
        let app = FakeActivator()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: FakeUpdateChecking(), app: app)
        menuBar.bringToFront()
        #expect(app.activations == 1)
        #expect(!app.terminated)
        menuBar.quit()
        #expect(app.terminated)
    }
}
