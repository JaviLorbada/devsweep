import DevSweepKit
import Foundation // swiftlint:disable:this unused_import - #expect's string literals need it
import Testing
@testable import DevSweepApp

@MainActor
@Suite("Simulators screen")
struct SimulatorsViewModelTests {
    private let preferences = Preferences(storage: InMemoryPreferencesStore())
    private let apps = FakeRunningApps()

    private func model(_ listings: FakeListings) -> SimulatorsViewModel {
        SimulatorsViewModel(scan: listings, preferences: self.preferences, apps: self.apps)
    }

    @Test(arguments: [true, false], [Simulator.Action.delete, .erase])
    func `only confirmation deletes or erases and a failure keeps the sheet open`(
        succeeds: Bool, action: Simulator.Action,
    ) async {
        let listings = FakeListings(extras: sampleExtras)
        listings.removes = succeeds
        let model = self.model(listings)
        let simulator = sampleSimulators[3]
        let request = SimulatorRequest(action: action, simulator: simulator)
        await model.confirm(request)
        model.ask(action, about: simulator)
        #expect(model.current == simulator)
        #expect(model.removal.pending == request)
        #expect(listings.askedToRemove.isEmpty)
        await model.confirm(request)
        #expect(listings.askedToRemove == ["\(action.rawValue) \(simulator.id)"])
        #expect(model.removal.pending == (succeeds ? nil : request))
        #expect(model.removal.error == (succeeds ? nil : action.failure))
        #expect(!model.removal.isRemoving)
        // A deleted device leaves the selection; an erased one keeps it.
        #expect(model.current == (succeeds && action == .delete ? sampleSimulators[2] : simulator))
    }

    @Test
    func `a booted device or an open Simulator prevents deleting or erasing`() async {
        let listings = FakeListings(extras: sampleExtras)
        let model = self.model(listings)
        model.ask(.erase, about: sampleSimulators[0])
        #expect(model.removal.pending == nil)
        #expect(model.removalBlock(for: sampleSimulators[0]) == "Shut down this simulator, then scan again.")

        let simulator = sampleSimulators[2]
        model.ask(.delete, about: simulator)
        #expect(model.canConfirmRemoval)
        self.apps.running = [.simulator]
        #expect(model.pendingRemovalBlock == "Quit Simulator first.")
        #expect(!model.canConfirmRemoval)

        self.apps.running = []
        self.apps.onRefresh = {
            #expect(model.isConfirmingRemoval)
            #expect(!model.canConfirmRemoval)
            self.apps.running = [.simulator]
        }
        defer { self.apps.onRefresh = nil }
        await model.confirm(SimulatorRequest(action: .delete, simulator: simulator))
        #expect(listings.askedToRemove.isEmpty)
        #expect(model.removal.pending?.simulator == simulator)
        #expect(model.removal.error == nil)
        self.apps.running = []
        #expect(model.canConfirmRemoval)
    }

    @Test(arguments: ["Booted", "Shutting Down"])
    func `an open sheet follows the latest simulator listing`(state: String) async {
        let listings = FakeListings(extras: sampleExtras)
        let model = self.model(listings)
        let simulator = sampleSimulators[2]
        model.ask(.delete, about: simulator)
        #expect(model.canConfirmRemoval)

        listings.isLoadingExtras = true
        #expect(model.pendingRemovalBlock == "Wait for the simulator listing to finish.")
        #expect(!model.canConfirmRemoval)

        listings.isLoadingExtras = false
        listings.extras = Extras(simulators: [
            Simulator(named: simulator.name, state: state, kilobytes: simulator.kilobytes, daysAgo: 0),
        ])
        #expect(model.pendingRemovalBlock == "Shut down this simulator, then scan again.")
        #expect(!model.canConfirmRemoval)
        await model.confirm(SimulatorRequest(action: .delete, simulator: simulator))

        listings.extras = Extras()
        #expect(model.pendingRemovalBlock == "This simulator is no longer listed.")
        #expect(!model.canConfirmRemoval)
        await model.confirm(SimulatorRequest(action: .delete, simulator: simulator))
        #expect(listings.askedToRemove.isEmpty)
        #expect(model.removal.error == nil)
    }

    @Test
    func `the simulators Xcode and Simulator show are listed apart from the ones Xcode made for previews and tests`() {
        let model = self.model(FakeListings(extras: sampleExtras))
        #expect(model.simulators.map(\.name) == [
            "iPhone 18 Pro Max", "iPhone 16 Pro", "iPhone Air", "iPad Pro 13-inch (M5)", "iPhone 17",
        ])
        #expect(model.previewsAndTests.map(\.name) == ["iPhone 17 Pro", "Clone 1 of iPhone 17 Pro Max"])
        #expect(self.model(FakeListings()).simulators.isEmpty)
    }

    @Test
    func `the inspector shows the selected simulator, else the first flagged one, else the first`() {
        let listings = FakeListings(extras: sampleExtras)
        let model = self.model(listings)
        // iPhone Air hasn't been used in 98 days, past the 90 the setting starts at.
        #expect(model.current == sampleSimulators[2])
        model.select(sampleSimulators[4])
        #expect(model.current == sampleSimulators[4])
        // Once the selected one is gone, the flagged one again.
        listings.extras = Extras(simulators: Array(sampleSimulators.prefix(4)))
        #expect(model.current == sampleSimulators[2])

        // With none flagged, the first; with none at all, none.
        let fresh = FakeListings(extras: Extras(simulators: [sampleSimulators[0], sampleSimulators[5]]))
        #expect(self.model(fresh).current == sampleSimulators[0])
        #expect(self.model(FakeListings()).current == nil)
    }

    @Test
    func `how long unused flags a simulator is the setting runtimes use`() {
        let model = self.model(FakeListings(extras: sampleExtras))
        self.preferences.staleDays = 30
        #expect(model.staleDays == 30)
        // iPhone 16 Pro, 54 days unused, is now the first flagged.
        #expect(model.current == sampleSimulators[1])
    }

    @Test(arguments: [true, false])
    func `delete all deletes the shut-down previews and tests ones and leaves the booted`(succeeds: Bool) async {
        let booted = Simulator(named: "iPhone 18 Pro", state: "Booted", kilobytes: 4096, daysAgo: 0, set: .previews)
        let listings = FakeListings(extras: Extras(simulators: sampleSimulators + [booted]))
        listings.removes = succeeds
        let model = self.model(listings)
        let deletion = SimulatorsDeletion(model.previewsAndTests)
        await model.confirm(deletion)
        model.askToDeleteAll()
        #expect(model.deletion.pending == deletion)
        #expect(deletion.skipped == [booted])
        model.ask(.delete, about: sampleSimulators[2])
        #expect(model.removal.pending == nil, "one sheet at a time")
        #expect(listings.askedToRemove.isEmpty)

        await model.confirm(deletion)
        #expect(listings.askedToRemove == sampleSimulators[3...4].map { "delete \($0.id)" })
        #expect(model.deletion.pending == (succeeds ? nil : deletion))
        #expect(model.deletion.error == (succeeds ? nil : SimulatorsDeletion.failure))
        #expect(model.previewsAndTests == (succeeds ? [booted] : Array(sampleSimulators[3...4]) + [booted]))
    }

    @Test
    func `delete all waits for Simulator to quit and for a shut-down one`() async throws {
        let booted = Simulator(named: "iPhone 18 Pro", state: "Booted", kilobytes: 1, daysAgo: 0, set: .previews)
        let onlyBooted = self.model(FakeListings(extras: Extras(simulators: [booted])))
        #expect(onlyBooted.deleteAllBlock == "Shut them down, then scan again.")

        let listings = FakeListings(extras: sampleExtras)
        let model = self.model(listings)
        self.apps.running = [.simulator]
        #expect(model.deleteAllBlock == "Quit Simulator first.")
        model.askToDeleteAll()
        #expect(model.deletion.pending == nil)

        self.apps.running = []
        model.askToDeleteAll()
        #expect(model.canConfirmDeletion)
        self.apps.running = [.simulator]
        #expect(model.pendingDeletionBlock == "Quit Simulator first.")
        #expect(!model.canConfirmDeletion)
        self.apps.running = []
        self.apps.onRefresh = {
            self.apps.running = [.simulator]
        }
        defer { self.apps.onRefresh = nil }
        try await model.confirm(#require(model.deletion.pending))
        #expect(listings.askedToRemove.isEmpty)
        #expect(model.deletion.pending != nil)
    }

    @Test
    func `the subtitle sums the simulators, or says they are being listed`() {
        let listings = FakeListings()
        listings.isLoadingExtras = true
        let model = self.model(listings)
        #expect(model.subtitle == "Listing simulators")
        listings.extras = sampleExtras
        #expect(model.subtitle == SimulatorsSubtitle(simulators: sampleSimulators, staleDays: 90, isLoading: true).text)
    }

    @Test
    func `each card says when it flags, and why it has none`() {
        let listings = FakeListings()
        listings.isLoadingExtras = true
        let model = self.model(listings)
        #expect(model.noSimulators == "Listing simulators…")
        #expect(model.noPreviewsOrTests == "Listing simulators…")
        listings.isLoadingExtras = false
        #expect(model.noSimulators == "No simulators found.")
        #expect(model.noPreviewsOrTests == "Xcode made none for previews or tests.")
        #expect(model.note == "flagged after 90 days unused")
        self.preferences.staleDays = 30
        #expect(model.note == "flagged after 30 days unused")
    }
}
