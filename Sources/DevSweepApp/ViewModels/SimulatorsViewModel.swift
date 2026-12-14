import DevSweepKit
import Foundation
import Observation

/// The Simulators screen's own state: the simulator selected, and what the
/// screen says under its title, on its cards and in its sheets: delete or erase
/// one, and delete all the previews and tests ones.
@MainActor
@Observable
final class SimulatorsViewModel {
    /// The simulator selected, by its UDID.
    private(set) var selectedID: String?
    /// What the sheet asks to do to which simulator, and how it went.
    let removal = Removal<SimulatorRequest>()
    /// What the Delete All sheet asks to delete, and how it went.
    let deletion = Removal<SimulatorsDeletion>()
    /// Covers both the running-app check and the action it allows, in either
    /// sheet.
    private(set) var isConfirmingRemoval = false
    private let scan: any Listings
    private let preferences: Preferences
    private let apps: any RunningApps

    init(scan: any Listings, preferences: Preferences, apps: any RunningApps) {
        self.scan = scan
        self.preferences = preferences
        self.apps = apps
    }

    /// Days unused before a simulator is flagged: the setting runtimes use.
    var staleDays: Int {
        self.preferences.staleDays
    }

    /// What the Simulators card says beside its title.
    var note: String {
        "flagged after \(self.staleDays) days unused"
    }

    /// What the Simulators card and the inspector say when there are none.
    var noSimulators: String {
        self.scan.isLoadingExtras ? "Listing simulators…" : "No simulators found."
    }

    /// What the Previews and tests card says when there are none.
    var noPreviewsOrTests: String {
        self.scan.isLoadingExtras ? "Listing simulators…" : "Xcode made none for previews or tests."
    }

    /// The simulators Xcode and Simulator show, the largest first.
    var simulators: [Simulator] {
        self.all.filter { $0.deviceSet == .default }
    }

    /// The ones Xcode made on its own, for SwiftUI previews and for running
    /// tests in parallel, the largest first.
    var previewsAndTests: [Simulator] {
        self.all.filter { $0.deviceSet != .default }
    }

    /// The selected simulator, or the first flagged one, or the first, in
    /// the order the screen lists them.
    var current: Simulator? {
        let listed = self.simulators + self.previewsAndTests
        return listed.first { $0.id == self.selectedID }
            ?? listed.first { $0.flagReason(staleDays: self.staleDays) != nil }
            ?? listed.first
    }

    func select(_ simulator: Simulator) {
        self.selectedID = simulator.id
    }

    /// Why deleting or erasing is blocked for the selected device.
    func removalBlock(for simulator: Simulator) -> LocalizedStringResource? {
        if let block = self.listingBlock {
            return block
        }
        guard let listed = self.all.first(where: {
            $0.id == simulator.id && $0.deviceSet == simulator.deviceSet
        }) else {
            return "This simulator is no longer listed."
        }

        if !listed.isShutdown {
            return "Shut down this simulator, then scan again."
        }
        return nil
    }

    /// The reason shown in the sheet while it awaits confirmation.
    var pendingRemovalBlock: LocalizedStringResource? {
        guard let request = self.removal.pending, !self.isConfirmingRemoval else {
            return nil
        }

        return self.removalBlock(for: request.simulator)
    }

    /// Whether the sheet can accept confirmation for the pending device.
    var canConfirmRemoval: Bool {
        self.removal.pending != nil && !self.isConfirmingRemoval && self.pendingRemovalBlock == nil
    }

    /// Opens the sheet that asks to delete or erase `simulator`.
    func ask(_ action: Simulator.Action, about simulator: Simulator) {
        guard !self.isAsking, self.removalBlock(for: simulator) == nil else {
            return
        }

        self.select(simulator)
        self.removal.clearError()
        self.removal.ask(SimulatorRequest(action: action, simulator: simulator))
    }

    /// Deletes or erases the simulator once Simulator is checked again. A
    /// deleted one leaves the selection; an erased one stays selected.
    func confirm(_ request: SimulatorRequest) async {
        guard self.removal.pending == request, !self.isConfirmingRemoval else {
            return
        }

        self.isConfirmingRemoval = true
        defer { self.isConfirmingRemoval = false }
        self.removal.clearError()
        await self.apps.refresh()
        guard self.removal.pending == request, self.removalBlock(for: request.simulator) == nil else {
            return
        }

        let done = await self.removal.run(request, failure: request.action.failure) { request in
            await self.scan.perform(request.action, on: [request.simulator])
        }
        if done, request.action == .delete {
            self.selectedID = nil
        }
    }

    /// Why Delete All is blocked for the previews and tests simulators.
    var deleteAllBlock: LocalizedStringResource? {
        if let block = self.listingBlock {
            return block
        }
        if !self.previewsAndTests.contains(where: \.isShutdown) {
            return "Shut them down, then scan again."
        }
        return nil
    }

    /// The reason shown in the Delete All sheet while it awaits confirmation.
    var pendingDeletionBlock: LocalizedStringResource? {
        guard self.deletion.pending != nil, !self.isConfirmingRemoval else {
            return nil
        }

        return self.listingBlock
    }

    var canConfirmDeletion: Bool {
        self.deletion.pending != nil && !self.isConfirmingRemoval && self.pendingDeletionBlock == nil
    }

    /// Opens the sheet that asks to delete the shut-down previews and tests
    /// simulators, naming the booted ones it leaves.
    func askToDeleteAll() {
        guard !self.isAsking, self.deleteAllBlock == nil else {
            return
        }

        self.deletion.clearError()
        self.deletion.ask(SimulatorsDeletion(self.previewsAndTests))
    }

    /// Deletes them once Simulator is checked again. simctl checks each is
    /// still shut down right before deleting it.
    func confirm(_ deletion: SimulatorsDeletion) async {
        guard self.deletion.pending == deletion, !self.isConfirmingRemoval else {
            return
        }

        self.isConfirmingRemoval = true
        defer { self.isConfirmingRemoval = false }
        self.deletion.clearError()
        await self.apps.refresh()
        guard self.deletion.pending == deletion, self.listingBlock == nil else {
            return
        }

        await self.deletion.run(deletion, failure: SimulatorsDeletion.failure) { deletion in
            await self.scan.perform(.delete, on: deletion.simulators)
        }
    }

    var subtitle: String {
        SimulatorsSubtitle(
            simulators: self.scan.extras?.simulators,
            staleDays: self.staleDays,
            isLoading: self.scan.isLoadingExtras,
        ).text
    }

    /// Whether a sheet is open or confirming, so another can't open.
    private var isAsking: Bool {
        self.removal.pending != nil || self.deletion.pending != nil || self.isConfirmingRemoval
    }

    /// Why nothing can be deleted or erased right now: Simulator is open, or
    /// the listing is still loading.
    private var listingBlock: LocalizedStringResource? {
        if self.apps.running.contains(.simulator) {
            return "Quit Simulator first."
        }
        if self.scan.isLoadingExtras {
            return "Wait for the simulator listing to finish."
        }
        return nil
    }

    private var all: [Simulator] {
        self.scan.extras?.simulators ?? []
    }
}
