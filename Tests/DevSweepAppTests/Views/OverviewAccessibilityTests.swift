import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import Testing
@testable import DevSweepApp

/// What VoiceOver finds on the overview's list: one element for each row,
/// saying what `SpokenRow` says, with what can be done to it as actions.
@MainActor
@Suite("Overview accessibility")
struct OverviewAccessibilityTests {
    private let fake = FakeApp()

    /// The overview's center, measured, with DerivedData selected.
    private func overview() -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        return (app, AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100))
    }

    private func rows(in tree: AccessibilityTree) -> [AccessibilityElement] {
        tree.all.filter { $0.actions.contains("Clean") }
    }

    @Test
    func `each row is one element saying its item as shown and whether it is marked`() {
        let (app, tree) = self.overview()
        let rows = self.rows(in: tree)
        let spoken = app.scan.tally.ordered.map { SpokenRow($0, marked: false, warning: nil) }
        #expect(rows.map(\.label) == spoken.map(\.label))
        #expect(rows.map(\.value) == spoken.map(\.value))
        #expect(rows.allSatisfy { $0.role == "AXButton" && $0.children.isEmpty })
        #expect(rows.filter(\.isSelected).map(\.label) == [rows[0].label])
    }

    @Test
    func `pressing a row selects it, and its Mark action marks it`() {
        let (app, tree) = self.overview()
        let rows = self.rows(in: tree)
        let ordered = app.scan.tally.ordered.map(\.item)
        rows[2].press()
        #expect(app.overview.selection == ordered[2])
        #expect(rows[2].actions == ["Mark", "Clean"])

        rows[2].perform("Mark")
        #expect(app.marks.marked == [ordered[2]])
    }

    @Test
    func `a marked row offers Unmark`() {
        let (app, _) = self.overview()
        let item = app.scan.tally.ordered[1].item
        app.marks.toggle(item)
        let tree = AccessibilityTree(OverviewContentView().environment(models: app), width: 900, height: 1100)
        let row = self.rows(in: tree)[1]
        #expect(row.actions == ["Unmark", "Clean"])
        row.perform("Unmark")
        #expect(app.marks.marked.isEmpty)
    }

    @Test
    func `a row's Clean action selects the item and asks to clean it`() async {
        let (app, tree) = self.overview()
        // Deleting for good always asks first, so nothing is cleaned.
        app.cleaning.moveToTrash = false
        let item = app.scan.tally.ordered[2].item
        self.rows(in: tree)[2].perform("Clean")
        await Condition { app.cleaning.pendingClean != nil }.met()
        #expect(app.overview.selection == item)
        #expect(app.cleaning.pendingClean?.items == [item])
    }

    @Test
    func `the items list is a heading`() {
        let (_, tree) = self.overview()
        #expect(tree.all.filter { $0.role == "AXHeading" }.map(\.label) == ["Items"])
    }
}
