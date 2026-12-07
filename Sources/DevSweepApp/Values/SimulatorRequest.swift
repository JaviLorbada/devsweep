import DevSweepKit

/// What a simulator's sheet asks to confirm: deleting it, or erasing it.
struct SimulatorRequest: Identifiable, Equatable {
    let action: Simulator.Action
    let simulator: Simulator

    var id: String {
        "\(self.action.rawValue) \(self.simulator.id)"
    }
}
