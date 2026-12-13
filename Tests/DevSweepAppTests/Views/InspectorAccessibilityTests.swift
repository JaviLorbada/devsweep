import DevSweepKit
import SwiftUI
import Testing
@testable import DevSweepApp

/// What VoiceOver finds in the overview's inspector: the item and its
/// sections as headings, and its size and state together.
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
}
