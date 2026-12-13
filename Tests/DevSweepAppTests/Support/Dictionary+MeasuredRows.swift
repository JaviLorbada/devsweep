import DevSweepKit
@testable import DevSweepApp

extension [Item: ScanRow] {
    /// `results` as rows, every one measured.
    init(measured results: [ItemResult]) {
        self.init(uniqueKeysWithValues: results.map { ($0.item, ScanRow(item: $0.item, state: .measured, result: $0)) })
    }
}
