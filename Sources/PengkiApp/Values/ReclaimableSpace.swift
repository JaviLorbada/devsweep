import Foundation
import PengkiKit

/// What Get Reclaimable Space answers: the total the window and the menu
/// bar show as reclaimable, and a sentence saying it and when the scan was.
/// Read from the scan as it is, so asking starts nothing.
struct ReclaimableSpace {
    let kilobytes: Int64
    let sentence: String

    init(_ tally: Tally, _ facts: StatusText.Facts) {
        self.kilobytes = tally.reclaimableKilobytes
        let name = ProductInfo.name
        if let startupError = facts.startupError {
            self.sentence = startupError
        } else if facts.isScanning {
            self.sentence = "\(name) is scanning, \(facts.measured) of \(facts.items) items measured. Ask again once "
                + "it's done."
        } else if let date = facts.lastScan ?? facts.previousScanDate {
            self.sentence = "\(name) can free \(SizeText.of(kilobytes: self.kilobytes)), from its scan "
                + "\(StatusText.relative(date, to: facts.now))."
        } else {
            self.sentence = "\(name) hasn't scanned yet."
        }
    }

    /// The total in bytes, for a shortcut to compare or show in its own words.
    var measurement: Foundation.Measurement<UnitInformationStorage> {
        Foundation.Measurement(value: Double(self.kilobytes) * 1024, unit: .bytes)
    }
}
