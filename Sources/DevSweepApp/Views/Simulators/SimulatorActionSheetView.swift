import DevSweepKit
import SwiftUI

/// Asks before deleting or erasing one simulator.
struct SimulatorActionSheetView: View {
    @Environment(SimulatorsViewModel.self) private var simulatorsViewModel
    @Environment(\.dismiss) private var dismiss
    let request: SimulatorRequest

    var body: some View {
        let action = self.request.action
        VStack(alignment: .leading, spacing: 14) {
            Text(action.question(self.request.simulator))
                .font(.title3.weight(.semibold))
            Text(self.request.simulator.detail)
                .foregroundStyle(.muted)
            Text(action.warning)
                .fixedSize(horizontal: false, vertical: true)
            if let blocked = self.simulatorsViewModel.pendingRemovalBlock {
                Text(blocked).foregroundStyle(.orange)
            } else if let error = self.simulatorsViewModel.removal.error {
                Text(error).foregroundStyle(.orange)
            }
            HStack {
                if self.simulatorsViewModel.isConfirmingRemoval {
                    ProgressView(action.progress).controlSize(.small)
                }
                Spacer()
                Button("Cancel", role: .cancel) {
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .disabled(self.simulatorsViewModel.isConfirmingRemoval)
                Button(action.title, role: .destructive) {
                    Task {
                        await self.simulatorsViewModel.confirm(self.request)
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
