import PengkiKit

/// What a clean left alone of one item: a line for each thing, saying why.
struct LeftAlone: Hashable {
    let item: Item
    let lines: [String]

    /// The item in one line: the only thing left alone, or how many.
    var summary: String {
        if let line = self.lines.first, self.lines.count == 1 {
            return line
        }

        return "\(self.item.name): \(self.lines.count) folders were left alone."
    }
}
