import DevSweepKit
import Foundation
import Testing
@testable import DevSweepApp

@Suite("The app's dependencies")
@MainActor
struct AppDependenciesTests {
    @Test
    func `Xcode and Simulator are asked of the workspace, and a named folder stands in for the Trash`() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).path
        let apps = WorkspaceRunningApps()
        let dependencies = Dependencies(app: ["DEVSWEEP_TRASH_FOLDER": folder], runningApps: apps)
        #expect(dependencies.tools.runningApps as? WorkspaceRunningApps === apps)
        let trash = try #require(dependencies.tools.trash as? FolderTrash)
        #expect(trash.folder == folder)
    }

    @Test
    func `without a named folder, items go to the real Trash`() {
        let dependencies = Dependencies(app: [:], runningApps: WorkspaceRunningApps())
        #expect(dependencies.tools.trash is SystemTrash)
    }
}
