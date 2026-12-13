import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import DevSweepKit
import Testing
@testable import DevSweepApp

/// What VoiceOver finds in the overview's blocks: the total with its word,
/// then the blocks as one group, largest first, whatever their place.
@MainActor
@Suite("Blocks accessibility")
struct BlocksAccessibilityTests {
    private let fake = FakeApp()

    private func blocks() -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        app.window.chartStyle = .blocks
        return (app, AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100))
    }

    @Test
    func `the total is read with its word`() {
        let (app, tree) = self.blocks()
        let total = SizeText.of(kilobytes: app.scan.tally.reclaimableKilobytes)
        #expect(tree.all.contains { $0.value == "\(total), reclaimable" })
    }

    @Test
    func `the blocks are one group, read largest first, and pressing one selects it`() throws {
        let (app, tree) = self.blocks()
        let group = try #require(tree.all.first { $0.label == "Items by size" })
        let largestFirst = app.scan.tally.live.sorted { $0.shownKilobytes > $1.shownKilobytes }
        let names = largestFirst.map { "\($0.item.name), \(SizeText.of(kilobytes: $0.shownKilobytes))" }
        #expect(group.children.map(\.label) == names)

        group.children[3].press()
        #expect(app.overview.selection == largestFirst[3].item)
    }
}
