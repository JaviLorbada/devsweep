import DevSweepKit
import SwiftUI

/// A card of simulators, or a line saying why it has none.
struct SimulatorsCardView<Accessory: View>: View {
    let title: String
    let note: String
    let simulators: [Simulator]
    /// What the card says when it has none.
    let empty: String
    /// The UDID of the one shown selected.
    let selectedID: String?
    let staleDays: Int
    let select: @MainActor (Simulator) -> Void
    /// What the title line holds at its end, such as a button.
    @ViewBuilder var accessory: Accessory

    var body: some View {
        ExtrasCardView(title: self.title, note: self.note, rowCount: self.simulators.count) {
            if self.simulators.isEmpty {
                EmptyExtrasRowView(text: self.empty)
            } else {
                let largest = Double(self.simulators.map(\.kilobytes).max() ?? 1)
                ForEach(self.simulators) { simulator in
                    Divider().opacity(0.6)
                    SimulatorRowView(
                        simulator: simulator,
                        largest: largest,
                        staleDays: self.staleDays,
                        isSelected: simulator.id == self.selectedID,
                    ) {
                        self.select(simulator)
                    }
                }
            }
        } accessory: {
            self.accessory
        }
    }
}

extension SimulatorsCardView where Accessory == EmptyView {
    init(
        title: String,
        note: String,
        simulators: [Simulator],
        empty: String,
        selectedID: String?,
        staleDays: Int,
        select: @escaping @MainActor (Simulator) -> Void,
    ) {
        self.init(
            title: title,
            note: note,
            simulators: simulators,
            empty: empty,
            selectedID: selectedID,
            staleDays: staleDays,
            select: select,
        ) {
            EmptyView()
        }
    }
}
