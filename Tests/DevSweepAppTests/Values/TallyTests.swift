import DevSweepKit
import Foundation
import Testing
@testable import DevSweepApp

@Suite("Tally")
struct TallyTests {
    @Test
    func `measured rows come first by size, then the one measuring, then the rest by the last scan`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.derivedData, .waiting, kilobytes: 0, previous: 50),
            ScanRow(.homebrew, .measuring, kilobytes: 5),
            ScanRow(.swiftpmCache, .measured, kilobytes: 90),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
            ScanRow(.gradleBuilds, .measured, kilobytes: 0),
        ])
        #expect(rows.ordered.map(\.item)
            == [.swiftpmCache, .npmCache, .gradleBuilds, .homebrew, .toolCaches, .derivedData])
        #expect(rows.live.map(\.item) == [.swiftpmCache, .npmCache], "nothing to clean in an empty one")
        #expect(rows.measuredCount == 3)
        #expect(rows.notMeasuredCount == 1)
        #expect(rows.measuringItems == [.homebrew])
        #expect(rows.progress == 0.5)
    }

    @Test
    func `the total counts this scan's sizes, the running counts and the last scan's for what is waiting`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.homebrew, .measuring, kilobytes: 5),
            ScanRow(.derivedData, .waiting, kilobytes: 0, previous: 50),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
        ])
        #expect(rows.reclaimableKilobytes == 65)
        #expect(rows.kilobytes(of: .xcode) == 50)
        #expect(rows.showsPrevious)
        #expect(rows.familyShowsPrevious(.xcode))
        #expect(!rows.familyShowsPrevious(.npm))
        #expect(rows.measuredKilobytes(of: .otherTools) == nil, "nothing known yet")
        #expect(rows.markedKilobytes([.npmCache, .homebrew]) == 10, "only what can be cleaned")
    }

    @Test
    func `a waiting row with no last scan weighs the average so far, and an unmeasured one nothing`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.swiftpmCache, .measured, kilobytes: 30),
            ScanRow(.derivedData, .waiting, kilobytes: 0),
            ScanRow(.homebrew, .waiting, kilobytes: 0, previous: 0),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
        ])
        #expect(rows.chartWeight(rows.rows[2]) == 20)
        #expect(rows.chartWeight(rows.rows[3]) == 1, "never nothing, so the segment shows")
        #expect(rows.chartWeight(rows.rows[4]) == 0)
        let waiting = ScanRow(.derivedData, .waiting, kilobytes: 0)
        #expect(Tally(ordered: [waiting]).chartWeight(waiting) == 1)
    }

    @Test
    func `the sidebar's sizes are the listings' sums, worktrees only those with nothing to lose`() {
        #expect(sampleExtras.xcodesKilobytes == 12_582_912 + 11_534_336)
        #expect(sampleExtras.runtimesKilobytes == 7_689_179 + 8_295_197 + 4_089_446)
        #expect(sampleExtras.removableWorktreesKilobytes == 2 * 623_000)
        #expect(sampleExtras.simulatorsKilobytes == 26_537_136 + 8192)
        #expect(sampleAndroid.studiosKilobytes == 3_500_000)
        #expect(sampleAndroid.sdkKilobytes == 9_000_000 + 120_000 + 150_000 + 900_000 + 6_000_000)
        #expect(sampleAndroid.gradleCachesKilobytes == 4_000_000)
    }
}
