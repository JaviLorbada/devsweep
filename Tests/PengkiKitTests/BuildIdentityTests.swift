import Foundation
import Testing
@testable import PengkiKit

@Suite("Build identity")
struct BuildIdentityTests {
    @Test
    func `a development build names its commit, and says when the tree had changes`() {
        let clean = BuildIdentity(info: ["PengkiCommit": "506cc8c", "PengkiTreeDirty": false])
        #expect(clean.commitDescription == "506cc8c")
        #expect(clean.statusNote == "Built from 506cc8c.")
        let dirty = BuildIdentity(info: ["PengkiCommit": "506cc8c", "PengkiTreeDirty": true])
        #expect(dirty.statusNote == "Built from 506cc8c with uncommitted changes.")
    }

    @Test
    func `a release keeps its status line clean, and an unpackaged run knows nothing`() {
        let release = BuildIdentity(info: ["PengkiCommit": "506cc8c", "PengkiReleaseSigned": true])
        #expect(release.commitDescription == "506cc8c")
        #expect(release.statusNote == nil)
        let unpackaged = BuildIdentity(info: [:])
        #expect(unpackaged.commit == nil && unpackaged.commitDescription == nil && unpackaged.statusNote == nil)
    }

    @Test
    func `a development build calls itself Pengki Dev and keeps its own data`() {
        let development = BuildIdentity(info: ["PengkiCommit": "506cc8c", "PengkiDevelopment": true])
        #expect(development.isDevelopment)
        #expect(development.appName == "Pengki Dev")
        #expect(development.supportFolder == "Pengki Dev")
        #expect(development.formerAppName == "DevSweep Dev")
        #expect(development.formerSupportFolder == "DevSweep Dev")
        for released in [BuildIdentity(info: ["PengkiDevelopment": false]), BuildIdentity(info: [:])] {
            #expect(!released.isDevelopment)
            #expect(released.appName == "Pengki")
            #expect(released.supportFolder == "Pengki")
            #expect(released.formerAppName == "DevSweep")
            #expect(released.formerSupportFolder == "DevSweep")
        }
    }

    @Test
    func `package_app.sh writes the keys the app reads`() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let script = try String(contentsOf: root.appending(path: "Scripts/package_app.sh"), encoding: .utf8)
        for key in ["PengkiCommit", "PengkiTreeDirty", "PengkiReleaseSigned", "PengkiDevelopment"] {
            #expect(script.contains("<key>\(key)</key>"), "\(key)")
        }
    }
}
