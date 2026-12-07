import DevSweepKit
import SwiftUI

/// The simulator selected, or why there is none.
struct SimulatorInspectorView: View {
    @Environment(SimulatorsViewModel.self) private var simulators

    var body: some View {
        if let simulator = self.simulators.current {
            let blocked = self.simulators.removalBlock(for: simulator)
            // Scrolls, so the column never asks the window for the height of
            // its text: at a small width that would be thousands of points.
            ScrollView {
                SimulatorDetailsView(simulator: simulator, staleDays: self.simulators.staleDays)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                VStack(alignment: .leading, spacing: 7) {
                    if let blocked {
                        Text(blocked).font(.callout).foregroundStyle(.muted)
                    }
                    HStack {
                        Button(Simulator.Action.erase.title) {
                            self.simulators.ask(.erase, about: simulator)
                        }
                        .buttonStyle(.glass)
                        Button(Simulator.Action.delete.title) {
                            self.simulators.ask(.delete, about: simulator)
                        }
                        .buttonStyle(.prominentAction)
                    }
                    .controlSize(.large)
                    .disabled(blocked != nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
            }
        } else {
            ContentUnavailableView(
                "No simulator",
                systemImage: "iphone",
                description: Text(self.simulators.noSimulators))
        }
    }
}
