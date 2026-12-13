import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Preferences")
struct PreferencesTests {
    @Test
    func `start from today's defaults`() {
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        #expect(preferences.projectFolders == [
            "~/Developer",
            "~/Development",
            "~/dev",
            "~/Documents/Workspace",
            "~/Projects",
        ])
        #expect(preferences.usesDefaultProjectFolders)
        #expect(preferences.skippedItems.isEmpty)
        #expect(preferences.staleDays == 90)
        #expect(preferences.moveToTrash)
        #expect(preferences.scanOnLaunch)
        #expect(preferences.showInMenuBar)
        #expect(preferences.showInDock)
        // The same folders the command line searches without PENGKI_PROJECT_DIRS.
        let config = preferences.scanConfig(environment: ["HOME": "/Users/someone"])
        #expect(config.projectDirectories.map { $0.replacing("~", with: "/Users/someone") }
            == ScanConfig.splitList(ScanConfig.defaultProjectDirectories(home: "/Users/someone")))
        #expect(config.listsKeptFolders, "the app counts kept folders, and warns at their rows")
    }

    @Test
    func `are kept, and read back by the next launch`() {
        let storage = InMemoryPreferencesStore()
        let preferences = Preferences(storage: storage)
        preferences.projectFolders = ["~/Code"]
        preferences.skippedItems = [.homebrew, .npmCache]
        preferences.staleDays = 30
        preferences.moveToTrash = false
        preferences.scanOnLaunch = false
        preferences.showInMenuBar = false
        preferences.showInDock = false

        let again = Preferences(storage: storage)
        #expect(again.projectFolders == ["~/Code"])
        #expect(again.skippedItems == [.homebrew, .npmCache])
        #expect(again.staleDays == 30)
        #expect(!again.moveToTrash)
        #expect(!again.scanOnLaunch)
        #expect(!again.showInMenuBar)
        #expect(!again.showInDock)
    }

    @Test
    func `shape the window's scan, while PENGKI_PROJECT_DIRS still wins`() {
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        preferences.projectFolders = ["~/Code", "/Volumes/Work"]
        preferences.skippedItems = [.homebrew]
        preferences.staleDays = 45
        let config = preferences.scanConfig(environment: ["HOME": "/Users/someone"])
        #expect(config.projectDirectories == ["~/Code", "/Volumes/Work"])
        #expect(config.skipped == [.homebrew])
        #expect(config.staleDays == 45)
        #expect(config.includeAndroid)
        #expect(config.includeSimulators)

        let overridden = preferences.scanConfig(environment: [
            "HOME": "/Users/someone",
            "PENGKI_PROJECT_DIRS": "/tmp/a:/tmp/b",
        ])
        #expect(overridden.projectDirectories == ["/tmp/a", "/tmp/b"])

        let formerName = preferences.scanConfig(environment: [
            "HOME": "/Users/someone",
            "DEVSWEEP_PROJECT_DIRS": "/tmp/c",
        ])
        #expect(formerName.projectDirectories == ["/tmp/c"])
    }

    @Test
    func `adds folders inside home with ~, once`() {
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        preferences.projectFolders = []
        preferences.addProjectFolder("/Users/someone/Code", home: "/Users/someone")
        preferences.addProjectFolder("/Users/someone/Code", home: "/Users/someone")
        preferences.addProjectFolder("/Users/someoneelse/Code", home: "/Users/someone")
        preferences.addProjectFolder("/Volumes/Work", home: "/Users/someone")
        #expect(preferences.projectFolders == ["~/Code", "/Users/someoneelse/Code", "/Volumes/Work"])
        preferences.restoreDefaultProjectFolders()
        #expect(preferences.usesDefaultProjectFolders)
    }

    @Test
    func `Show in Dock reads off without the menu bar item, and the saved choice comes back with it`() {
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        #expect(preferences.showInDockSwitch)
        preferences.showInMenuBar = false
        #expect(!preferences.showInDockSwitch)
        #expect(preferences.showInDock, "the saved choice is kept")
        preferences.showInMenuBar = true
        #expect(preferences.showInDockSwitch)

        preferences.showInDockSwitch = false
        #expect(!preferences.showInDock)
    }

    @Test
    func `keep the threshold within its range`() {
        let storage = InMemoryPreferencesStore()
        storage.set(0, forKey: Preferences.Key.staleDays)
        #expect(Preferences(storage: storage).staleDays == Preferences.staleDaysRange.lowerBound)
    }
}
