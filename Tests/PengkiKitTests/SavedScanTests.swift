import Foundation
import Testing
@testable import PengkiKit

@Suite("Saved scans")
struct SavedScanTests {
    private func sample(home: String) -> SavedScan {
        let breakdown = DerivedDataBreakdown(
            compilationCacheKilobytes: 10,
            moduleCacheKilobytes: 2,
            otherKilobytes: 1,
            projects: [
                DerivedDataProject(
                    name: "A/A",
                    status: .built("2026-10-20"),
                    kilobytes: 5,
                    folder: "/dd/A",
                    workspacePath: "/w/A",
                ),
                DerivedDataProject(name: "B/B", status: .gone, kilobytes: 3, folder: "/dd/B", workspacePath: "/w/B"),
            ],
        )
        return SavedScan(
            date: Date(timeIntervalSince1970: 1_792_000_000),
            home: home,
            results: [
                ItemResult(
                    item: .derivedData,
                    paths: ["\(home)/dd"],
                    kilobytes: 21,
                    location: "~/dd",
                    derivedData: breakdown,
                ),
                ItemResult(
                    item: .swiftpmBuilds,
                    paths: [],
                    kilobytes: 0,
                    location: ".build next to a Package.swift, in project folders",
                    folderKilobytes: [:],
                    kept: [KeptFolder(
                        path: "\(home)/App/.build",
                        repository: "\(home)/App/.build/Clone",
                        kilobytes: 146,
                    )],
                ),
                ItemResult(
                    item: .homebrew,
                    paths: [],
                    kilobytes: 0,
                    location: "brew cleanup --prune=all",
                    sizeKnown: false,
                ),
            ],
            extras: Extras(
                xcodes: [InstalledXcode(
                    path: "/Applications/Xcode.app",
                    version: "27.2",
                    build: "27B48",
                    kilobytes: 9,
                    lastOpened: Date(timeIntervalSince1970: 1_791_000_000),
                    isSelected: true,
                )],
                runtimes: [SimulatorRuntime(
                    id: "R",
                    identifier: "i",
                    platform: "iOS",
                    version: "27.1",
                    build: "b",
                    kilobytes: 7,
                    lastUsedDay: nil,
                    daysSinceUsed: nil,
                    simulatorCount: 0,
                )],
                simulators: [Simulator(
                    id: "S",
                    name: "iPhone 18",
                    runtime: "iOS 27.1",
                    state: "Shutdown",
                    kilobytes: 5,
                    lastUsedDay: "2026-10-20",
                    daysSinceUsed: 1,
                    deviceSet: .previews,
                    isAvailable: false,
                )],
            ),
        )
    }

    @Test
    func `A saved scan comes back as it was, for the same home`() throws {
        let home = FakeHome()
        let store = ScanStore.standard(home: home.home)
        #expect(store.url.path(percentEncoded: false).hasSuffix("/Library/Application Support/Pengki/last-scan.json"))
        #expect(store.load(home: home.home) == nil)
        try store.save(self.sample(home: home.home))
        #expect(store.load(home: home.home) == self.sample(home: home.home))
    }

    @Test
    func `A scan of another folder, another version or a broken file is ignored`() throws {
        let home = FakeHome()
        let store = ScanStore.standard(home: home.home)
        try store.save(self.sample(home: "/somewhere/else"))
        #expect(store.load(home: home.home) == nil)

        var old = self.sample(home: home.home)
        old.version = 0
        try store.save(old)
        #expect(store.load(home: home.home) == nil)

        try Data("{ not json".utf8).write(to: store.url)
        #expect(store.load(home: home.home) == nil)
    }

    @Test
    func `The last scan from before the rename comes back until one is saved under the new name`() throws {
        let home = FakeHome()
        let store = ScanStore.standard(home: home.home)
        let former = try #require(store.formerURL)
        #expect(former.path(percentEncoded: false).hasSuffix("/Library/Application Support/DevSweep/last-scan.json"))
        try ScanStore(url: former).save(self.sample(home: home.home))
        #expect(store.load(home: home.home) == self.sample(home: home.home))

        var newer = self.sample(home: home.home)
        newer.date = Date(timeIntervalSince1970: 1_793_000_000)
        try store.save(newer)
        #expect(store.load(home: home.home) == newer)
        #expect(ScanStore(url: former).load(home: home.home) == self.sample(home: home.home))
    }

    @Test
    func `A scan saved before simulators were listed comes back with none`() throws {
        let extras = try JSONDecoder().decode(Extras.self, from: Data(#"{ "xcodes": [], "runtimes": [] }"#.utf8))
        #expect(extras.simulators.isEmpty)
    }
}
