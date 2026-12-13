import DevSweepKit
@testable import DevSweepApp

extension Tally {
    /// `rows`, in that order.
    init(ordered rows: [ScanRow]) {
        self.init(order: rows.map(\.item), rows: Dictionary(uniqueKeysWithValues: rows.map { ($0.item, $0) }))
    }

    /// `results` as rows, every one measured, in that order.
    init(measured results: [ItemResult]) {
        self.init(order: results.map(\.item), rows: [Item: ScanRow](measured: results))
    }
}
