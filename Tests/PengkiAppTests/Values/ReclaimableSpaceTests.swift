import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Reclaimable space")
struct ReclaimableSpaceTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let tally = Tally(measured: [
        ItemResult(.derivedData, kilobytes: 3 * 1024 * 1024),
        ItemResult(.homebrew, kilobytes: 1024 * 1024),
    ])

    @Test
    func `a finished scan says how much it can free and when it scanned`() {
        let facts = StatusText.Facts(
            measured: 2,
            items: 2,
            lastScan: self.now.addingTimeInterval(-3 * 3600),
            now: self.now,
        )
        let space = ReclaimableSpace(self.tally, facts)
        #expect(space.kilobytes == 4 * 1024 * 1024)
        let size = SizeText.of(kilobytes: 4 * 1024 * 1024)
        #expect(space.sentence == "Pengki can free \(size), from its scan 3 hours ago.")
        #expect(space.measurement.converted(to: .bytes).value == 4 * 1024 * 1024 * 1024)
    }

    @Test
    func `the scan kept from the last launch answers with its own date`() {
        let facts = StatusText.Facts(
            showsPrevious: true,
            previousScanDate: self.now.addingTimeInterval(-90),
            now: self.now,
        )
        #expect(ReclaimableSpace(self.tally, facts).sentence.hasSuffix("from its scan 1 minute ago."))
    }

    @Test
    func `while a scan runs, it says how far it got and to ask again`() {
        let facts = StatusText.Facts(isScanning: true, measured: 1, items: 2, now: self.now)
        #expect(ReclaimableSpace(self.tally, facts).sentence
            == "Pengki is scanning, 1 of 2 items measured. Ask again once it's done.")
    }

    @Test
    func `before any scan, or with no home to scan, it says so`() {
        #expect(ReclaimableSpace(Tally(measured: []), StatusText.Facts()).sentence == "Pengki hasn't scanned yet.")
        let broken = StatusText.Facts(startupError: "No home folder to scan.")
        #expect(ReclaimableSpace(self.tally, broken).sentence == "No home folder to scan.")
    }
}
