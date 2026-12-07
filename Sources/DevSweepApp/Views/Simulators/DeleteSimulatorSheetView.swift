import DevSweepKit
import SwiftUI

struct DeleteSimulatorSheetView: View {
    @Environment(SimulatorsViewModel.self) private var simulatorsViewModel
    @Environment(\.dismiss) private var dismiss
    let simulator: Simulator

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Delete \(self.simulator.name)?")
                .font(.title3.weight(.semibold))
            Text(self.simulator.detail)
                .foregroundStyle(.muted)
            Text("This permanently deletes the simulator and all its apps and data. Nothing goes to the Trash.")
                .fixedSize(horizontal: false, vertical: true)
            if let blocked = self.simulatorsViewModel.pendingRemovalBlock {
                Text(blocked).foregroundStyle(.orange)
            } else if let error = self.simulatorsViewModel.removal.error {
                Text(error).foregroundStyle(.orange)
            }
            HStack {
                if self.simulatorsViewModel.isConfirmingRemoval {
                    ProgressView("Deleting…").controlSize(.small)
                }
                Spacer()
                Button("Cancel", role: .cancel) {
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .disabled(self.simulatorsViewModel.isConfirmingRemoval)
                Button("Delete Simulator", role: .destructive) {
                    Task {
                        await self.simulatorsViewModel.remove(self.simulator)
                    }
                }
                .disabled(!self.simulatorsViewModel.canConfirmRemoval)
            }
        }
        .padding(20)
        .frame(width: 460)
        .interactiveDismissDisabled(self.simulatorsViewModel.isConfirmingRemoval)
    }
}
