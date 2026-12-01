import DevSweepKit
import Foundation
import Testing
@testable import DevSweepApp

@Suite("The app's dependencies")
@MainActor
struct AppDependenciesTests {
    @Test
    func `Xcode and Simulator are asked of the workspace`() {
        let apps = WorkspaceRunningApps()
        let dependencies = Dependencies(app: [:], runningApps: apps)
        #expect(dependencies.tools.runningApps as? WorkspaceRunningApps === apps)
    }

    @Test
    func `a debug build trashes into the folder DEVSWEEP_TRASH_FOLDER names, a release one the real Trash`() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).path
        let dependencies = Dependencies(app: ["DEVSWEEP_TRASH_FOLDER": folder], runningApps: WorkspaceRunningApps())
        #if DEBUG
        let trash = try #require(dependencies.tools.trash as? FolderTrash)
        #expect(trash.folder == folder)
        #else
        #expect(dependencies.tools.trash is SystemTrash)
        #endif
    }

    @Test
    func `without a named folder, items go to the real Trash`() {
        let dependencies = Dependencies(app: [:], runningApps: WorkspaceRunningApps())
        #expect(dependencies.tools.trash is SystemTrash)
    }
}
