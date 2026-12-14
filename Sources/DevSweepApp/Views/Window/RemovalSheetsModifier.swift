import SwiftUI

/// The sheets that ask before removing what a scan listed: a runtime, a
/// simulator, the previews and tests simulators, or a worktree.
struct RemovalSheetsModifier: ViewModifier {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(SimulatorsViewModel.self) private var simulators
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan

    func body(content: Content) -> some View {
        @Bindable var runtimeRemoval = self.runtimes.removal
        @Bindable var simulatorRemoval = self.simulators.removal
        @Bindable var simulatorsDeletion = self.simulators.deletion
        @Bindable var worktreeRemoval = self.worktrees.removal
        content
            .sheet(item: $runtimeRemoval.pending) { runtime in
                RemoveRuntimeSheetView(runtime: runtime)
                    .environment(self.runtimes)
            }
            .sheet(item: $simulatorRemoval.pending) { request in
                SimulatorActionSheetView(request: request)
                    .environment(self.simulators)
            }
            .sheet(item: $simulatorsDeletion.pending) { deletion in
                DeleteSimulatorsSheetView(deletion: deletion)
                    .environment(self.simulators)
            }
            .sheet(item: $worktreeRemoval.pending) { worktree in
                RemoveWorktreeSheetView(worktree: worktree)
                    .environment(self.worktrees)
                    .environment(self.scan)
            }
    }
}
