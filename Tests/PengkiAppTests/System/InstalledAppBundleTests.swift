import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("The app's own file")
struct InstalledAppBundleTests {
    private let temp = TemporaryHome()

    private var applications: URL {
        URL(fileURLWithPath: "\(self.temp.root)/Applications")
    }

    private func app(_ name: String) throws -> URL {
        let url = self.applications.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test
    func `renames in a folder it can write to, not in a read-only one or a translocated copy`() throws {
        let url = try self.app("DevSweep.app")
        let bundle = InstalledAppBundle(url: url)
        #expect(bundle.canRename(url))
        // Writable here, so only the path refuses it.
        let translocated = try self.app("AppTranslocation/0A1B/d/DevSweep.app")
        #expect(!bundle.canRename(translocated))

        let folder = self.applications.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        }
        #expect(!bundle.canRename(url))
    }

    @Test
    func `moves the app, but never onto something already there`() throws {
        let url = try self.app("DevSweep.app")
        let taken = try self.app("Pengki.app")
        let bundle = InstalledAppBundle(url: url)
        #expect(throws: (any Error).self) {
            try bundle.move(url, to: taken)
        }
        #expect(bundle.exists(url) && bundle.exists(taken))

        try FileManager.default.removeItem(at: taken)
        try bundle.move(url, to: taken)
        #expect(!bundle.exists(url))
        #expect(bundle.exists(taken))
    }
}
