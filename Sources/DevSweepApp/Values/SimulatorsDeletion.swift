import DevSweepKit

/// What the Delete All sheet asks to confirm: every shut-down simulator Xcode
/// made for previews and tests, and the booted ones it leaves.
struct SimulatorsDeletion: Identifiable, Equatable {
    /// What the sheet says when simctl deletes only some, or none.
    static let failure = "Couldn’t delete all of them. Scan again to check what’s left."

    let simulators: [Simulator]
    /// Booted, so simctl can't delete them.
    let skipped: [Simulator]

    init(_ listed: [Simulator]) {
        self.simulators = listed.filter(\.isShutdown)
        self.skipped = listed.filter { !$0.isShutdown }
    }

    var id: [String] {
        self.simulators.map(\.id)
    }

    /// "Delete 3 simulators for previews and tests?"
    var question: String {
        let count = self.simulators.count == 1 ? "1 simulator" : "\(self.simulators.count) simulators"
        return "Delete \(count) for previews and tests?"
    }

    /// What they take together.
    var size: String {
        SizeText.of(kilobytes: self.simulators.reduce(0) { $0 + $1.kilobytes })
    }

    var warning: String {
        "This permanently deletes them and all their apps and data. Nothing goes to the Trash. "
            + "Xcode makes new ones when it needs them."
    }

    /// Names the booted ones it leaves, or nil when there are none.
    var skippedNote: String? {
        guard let last = self.skipped.last?.name else {
            return nil
        }

        let others = self.skipped.dropLast().map(\.name)
        if others.isEmpty {
            return "\(last) is booted, so it stays."
        }
        return "\(others.joined(separator: ", ")) and \(last) are booted, so they stay."
    }
}
