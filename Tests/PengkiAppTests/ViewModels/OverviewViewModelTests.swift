import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Overview")
struct OverviewViewModelTests {
    private let window = FakeNavigation(.worktrees)
    /// DerivedData the biggest; SwiftPM's builds and cache, the cache bigger;
    /// npm's cache with nothing in it.
    private let scan = FakeScanResults([
        ItemResult(.derivedData, kilobytes: 256),
        ItemResult(.swiftpmBuilds, kilobytes: 64),
        ItemResult(.swiftpmCache, kilobytes: 192),
        ItemResult(.npmCache, kilobytes: 0),
    ])
    private let cleaning = FakeCleaning()
    private let totals = FakeCleaningTotals()
    private let apps = FakeRunningApps()

    private var overview: OverviewViewModel {
        OverviewViewModel(
            window: self.window,
            scan: self.scan,
            cleaning: self.cleaning,
            totals: self.totals,
            apps: self.apps,
        )
    }

    @Test
    func `picking a family shows the overview with its biggest item selected`() {
        let overview = self.overview
        overview.pick(.swiftPackages)
        #expect(self.window.screen == .overview)
        #expect(overview.selection == .swiftpmCache)
        // Nothing of npm's can be cleaned: its biggest row is still selected.
        overview.pick(.npm)
        #expect(overview.selection == .npmCache)
    }

    @Test
    func `a scan's end selects the biggest item, only when nothing is selected`() {
        let overview = self.overview
        overview.selectFirstIfNone()
        #expect(overview.selection == .derivedData)
        overview.select(.swiftpmCache)
        overview.selectFirstIfNone()
        #expect(overview.selection == .swiftpmCache)
    }

    @Test
    func `while a scan runs, the rows being measured lead the list, by the last scan's size`() {
        self.scan.tally = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.homebrew, .measuring, kilobytes: 40, previous: 10),
            ScanRow(.derivedData, .measuring, kilobytes: 5, previous: 50),
            ScanRow(.swiftpmCache, .measured, kilobytes: 90),
            ScanRow(.toolCaches, .waiting, kilobytes: 0, previous: 70),
        ])
        // Homebrew counts past DerivedData without passing it: no row moves as it counts.
        #expect(self.overview.rows.map(\.item) == [.derivedData, .homebrew, .swiftpmCache, .npmCache, .toolCaches])
    }

    @Test
    func `once nothing is being measured, the list is largest first`() {
        #expect(self.overview.rows.map(\.item) == [.derivedData, .swiftpmCache, .swiftpmBuilds, .npmCache])
    }

    @Test
    func `clean on a row selects the item and asks to clean it`() async {
        let overview = self.overview
        overview.select(.derivedData)
        await overview.clean(.swiftpmCache)
        #expect(overview.selection == .swiftpmCache)
        #expect(self.cleaning.requests == [[.swiftpmCache]])
    }

    @Test
    func `clean marked asks to clean the ticked items and keeps the selection`() async {
        let overview = self.overview
        overview.select(.npmCache)
        await overview.clean([.derivedData, .swiftpmCache])
        #expect(self.cleaning.requests == [[.derivedData, .swiftpmCache]])
        #expect(overview.selection == .npmCache)
    }

    @Test
    func `the inspector asks to clean an item's ticked parts and to put an item back`() async {
        let overview = self.overview
        await overview.cleanMarkedParts(of: .derivedData)
        await overview.putBack(.swiftpmCache)
        #expect(self.cleaning.partsRequests == [.derivedData])
        #expect(self.cleaning.putBacks == [.swiftpmCache])
        #expect(self.cleaning.requests.isEmpty)
    }

    @Test
    func `the status line says what the scan found, what is open, and what this session cleaned`() {
        let overview = self.overview
        #expect(overview.statusLine == "Not scanned yet.")
        let now = Date()
        self.scan.statusFacts = StatusText.Facts(measured: 4, items: 4, lastScan: now, now: now)
        #expect(overview.statusLine.hasPrefix("Scanned just now, 4 items."))
        self.totals.trashedThisSession = 1024
        #expect(overview.statusLine.hasSuffix("\(SizeText.of(kilobytes: 1024)) moved to Trash this session."))
        #expect(overview.subtitle.hasPrefix(overview.statusLine))
    }
}
