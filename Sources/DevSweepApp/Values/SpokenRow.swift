import DevSweepKit

/// What VoiceOver says for an overview row: the item as the row names it,
/// then its size or what is happening to it, whether it is marked, and a
/// kept folder's warning.
struct SpokenRow {
    let row: ScanRow
    let marked: Bool
    let warning: String?

    init(_ row: ScanRow, marked: Bool, warning: String?) {
        self.row = row
        self.marked = marked
        self.warning = warning
    }

    /// "Tool caches (3), Other tools".
    var label: String {
        "\(self.row.result?.label ?? self.row.item.name), \(self.row.item.family.name)"
    }

    /// "204.8 GB, not marked", or "measuring, 1 MB so far" for a row that
    /// can't be marked yet.
    var value: String {
        let marks = self.row.isLive ? (self.marked ? "marked" : "not marked") : nil
        let sentence = [self.state, marks].compactMap(\.self).joined(separator: ", ")
        return self.warning.map { "\(sentence). \($0)" } ?? sentence
    }

    private var state: String {
        switch self.row.state {
        case .waiting where self.row.showsPrevious && self.row.shownKilobytes > 0:
            "\(SizeText.of(kilobytes: self.row.shownKilobytes)), from the last scan"
        case .waiting:
            "waiting"
        case .measuring where self.row.progressBytes > 0:
            "measuring, \(SizeText.of(bytes: self.row.progressBytes)) so far"
        case .measuring:
            "measuring"
        case .notMeasured:
            "not measured"
        case .cleaning:
            "cleaning, \(SizeText.of(kilobytes: self.row.leftKilobytes)) left"
        case .cleaned:
            "\(SizeText.of(kilobytes: self.row.kilobytes)), \(self.row.canPutBack ? "in the Trash" : "deleted")"
        case .measured where !self.row.sizeKnown && self.row.kilobytes == 0:
            "size unknown"
        case .measured where !self.row.isLive:
            "nothing to clean"
        case .measured:
            SizeText.of(kilobytes: self.row.kilobytes)
        }
    }
}
