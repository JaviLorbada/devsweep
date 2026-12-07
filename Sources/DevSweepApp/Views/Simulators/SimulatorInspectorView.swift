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
                    // Stacked, full width: the erase button's name, Simulator's
                    // own, doesn't fit beside Delete in the inspector's column.
                    VStack(spacing: 8) {
                        Button {
                            self.simulators.ask(.erase, about: simulator)
                        } label: {
                            Text(Simulator.Action.erase.title).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)
                        Button {
                            self.simulators.ask(.delete, about: simulator)
                        } label: {
                            Text(Simulator.Action.delete.title).frame(maxWidth: .infinity)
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
                description: Text(self.simulators.noSimulators),
            )
        }
    }
}
