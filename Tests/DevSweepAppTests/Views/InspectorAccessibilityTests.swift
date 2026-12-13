import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import DevSweepKit
import Testing
@testable import DevSweepApp

/// What VoiceOver finds in the overview's inspector: the item and its
/// sections as headings, its size and state together, and one element for
/// each line of its lists, which VO-Space presses as Space does.
@MainActor
@Suite("Inspector accessibility")
struct InspectorAccessibilityTests {
    private let fake = FakeApp()

    /// The inspector, with DerivedData selected.
    private func inspector(_ results: [ItemResult] = sampleResults) -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(results)
        return (app, AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 1400))
    }

    @Test
    func `the item and its sections are headings, and its size is read with its state`() {
        let (_, tree) = self.inspector()
        let headings = tree.all.filter { $0.role == "AXHeading" }.map(\.label)
        #expect(headings == ["Xcode DerivedData", "Where", "What happens", "Inside"])
        #expect(tree.all.contains { $0.value == "204.8 GB, reclaimable" })
    }

    @Test
    func `each line is one element saying its size, status and mark, and pressing ticks it`() throws {
        let (app, tree) = self.inspector()
        let line = try #require(tree.all.first { $0.label == "AVeryLongFolderName-1" })
        #expect(line.value == "48.1 GB, built 2026-10-21, not marked")
        #expect(line.role == "AXButton" && line.children.isEmpty)
        let cache = try #require(tree.all.first { $0.label == "Shared compilation cache" })
        #expect(cache.value == "44.0 GB, not marked")

        cache.press()
        #expect(app.marks.markedParts(of: .derivedData) == [.compilationCache])
    }

    @Test
    func `the line that sums the rest opens when pressed`() throws {
        let (_, tree) = self.inspector()
        let rest = try #require(tree.all.first { $0.label == "3 more projects" })
        #expect(rest.value == "20.9 GB")
        rest.press()
        #expect(tree.all.contains { $0.label == "AVeryLongFolderName-8" })
    }

    @Test
    func `a kept folder's line says its folder and why it was kept, and pressing ticks it`() throws {
        let ferris = "/Users/someone/Developer/ferris/target"
        let (app, tree) = self.inspector([ItemResult(
            item: .cargoBuilds,
            paths: [ferris],
            kilobytes: 8192,
            location: "",
            kept: [KeptFolder(path: ferris, repository: ferris, kilobytes: 8192)],
        )])
        let line = try #require(tree.all.first { $0.label == "ferris" })
        #expect(line.value.hasPrefix(SizeText.of(kilobytes: 8192)))
        #expect(line.value.contains("ferris/target"))
        #expect(line.value.hasSuffix("not marked"))
        #expect(line.children.isEmpty)

        line.press()
        #expect(app.marks.markedParts(of: .cargoBuilds) == [.folder(ferris)])
    }
}
