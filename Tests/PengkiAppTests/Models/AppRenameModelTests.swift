import Foundation
import ServiceManagement
import Testing
@testable import PengkiApp

@MainActor
@Suite("Renaming the app's file")
struct AppRenameModelTests {
    private struct Refusal: Error {}

    private let temp = TemporaryHome()

    private var applications: URL {
        URL(fileURLWithPath: "\(self.temp.root)/Applications")
    }

    private func bundle(_ name: String) -> FakeAppBundle {
        FakeAppBundle(url: self.applications.appending(path: name, directoryHint: .isDirectory))
    }

    private func model(
        _ bundle: FakeAppBundle,
        loginItem: FakeLoginItem = FakeLoginItem(),
        arguments: [String] = [],
        development: Bool = false,
    ) -> AppRenameModel {
        AppRenameModel(
            bundle: bundle,
            loginItem: loginItem,
            arguments: arguments,
            formerName: development ? "DevSweep Dev" : "DevSweep",
            name: development ? "Pengki Dev" : "Pengki",
        )
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: self.applications.appending(path: name).path(percentEncoded: false))
    }

    @Test
    func `renames DevSweep.app to Pengki.app in its folder, and relaunches it from there`() {
        let bundle = self.bundle("DevSweep.app")
        #expect(self.model(bundle).renameAndRelaunch())
        #expect(!self.exists("DevSweep.app"))
        #expect(self.exists("Pengki.app"))
        #expect(bundle.relaunches.map(\.url.lastPathComponent) == ["Pengki.app"])
        #expect(bundle.relaunches.map(\.arguments) == [[]])
    }

    @Test
    func `renames a development build, DevSweep Dev.app, to Pengki Dev.app`() {
        let bundle = self.bundle("DevSweep Dev.app")
        #expect(self.model(bundle, development: true).renameAndRelaunch())
        #expect(self.exists("Pengki Dev.app"))
        #expect(bundle.relaunches.map(\.url.lastPathComponent) == ["Pengki Dev.app"])
    }

    @Test
    func `leaves Pengki.app, or a copy someone named otherwise, as it is`() {
        for name in ["Pengki.app", "DevSweep 2.app", "DevSweep Dev.app"] {
            let bundle = self.bundle(name)
            #expect(!self.model(bundle).renameAndRelaunch())
            #expect(self.exists(name))
            #expect(bundle.relaunches.isEmpty)
        }
    }

    @Test
    func `never replaces a Pengki.app already there`() throws {
        let bundle = self.bundle("DevSweep.app")
        let other = self.bundle("Pengki.app")
        let marker = other.url.appending(path: "kept")
        try Data("theirs".utf8).write(to: marker)
        #expect(!self.model(bundle).renameAndRelaunch())
        #expect(self.exists("DevSweep.app"))
        #expect(try String(contentsOf: marker, encoding: .utf8) == "theirs")
        #expect(bundle.relaunches.isEmpty)
    }

    @Test
    func `leaves a copy it can't rename in its folder for a later launch`() {
        let bundle = self.bundle("DevSweep.app")
        bundle.renamable = false
        #expect(!self.model(bundle).renameAndRelaunch())
        #expect(self.exists("DevSweep.app"))
        bundle.renamable = true
        #expect(self.model(bundle).renameAndRelaunch())
        #expect(self.exists("Pengki.app"))
    }

    @Test
    func `carries on as it is when the move fails`() {
        let bundle = self.bundle("DevSweep.app")
        bundle.moveRefusal = Refusal()
        #expect(!self.model(bundle).renameAndRelaunch())
        #expect(self.exists("DevSweep.app"))
        #expect(bundle.relaunches.isEmpty)
    }

    @Test
    func `gives the file its old name back when the relaunch can't be set up`() {
        let bundle = self.bundle("DevSweep.app")
        bundle.relaunchRefusal = Refusal()
        #expect(!self.model(bundle).renameAndRelaunch())
        #expect(self.exists("DevSweep.app"))
        #expect(!self.exists("Pengki.app"))
    }

    @Test
    func `tells the renamed copy that Open at login was on`() {
        for status in [SMAppService.Status.enabled, .requiresApproval] {
            let bundle = self.bundle("DevSweep.app")
            let loginItem = FakeLoginItem()
            loginItem.status = status
            #expect(self.model(bundle, loginItem: loginItem).renameAndRelaunch())
            #expect(bundle.relaunches.map(\.arguments) == [[AppRenameModel.openedAtLoginArgument]])
            try? FileManager.default.removeItem(at: self.applications.appending(path: "Pengki.app"))
        }
    }

    @Test
    func `the renamed copy turns Open at login back on only when macOS lost it`() {
        let bundle = self.bundle("Pengki.app")
        let lost = FakeLoginItem()
        lost.status = .notFound
        self.model(bundle, loginItem: lost, arguments: [AppRenameModel.openedAtLoginArgument]).restoreLoginItem()
        #expect(lost.asked == [true])
        #expect(lost.status == .enabled)

        let kept = FakeLoginItem()
        kept.status = .enabled
        self.model(bundle, loginItem: kept, arguments: [AppRenameModel.openedAtLoginArgument]).restoreLoginItem()
        #expect(kept.asked.isEmpty)

        let neverOn = FakeLoginItem()
        neverOn.status = .notRegistered
        self.model(bundle, loginItem: neverOn).restoreLoginItem()
        #expect(neverOn.asked.isEmpty)
    }
}
