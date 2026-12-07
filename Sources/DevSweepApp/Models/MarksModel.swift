import DevSweepKit
import Observation

/// What is ticked to clean: whole items in the list, and parts of an item
/// in its inspector. The three biggest that can start ticked do, once a
/// scan is done.
@MainActor
@Observable
final class MarksModel: Marking {
    private(set) var marked: Set<Item> = []
    /// Parts of items ticked in the inspector, cleaned on their own.
    private(set) var partMarks: [Item: Set<ItemPart>] = [:]
    /// Whether the marks were changed since the scan started, so the
    /// defaults leave them alone.
    private var touched = false
    private let scan: any ScanResults

    init(scan: any ScanResults) {
        self.scan = scan
    }

    /// The ticked rows that can be cleaned, largest first.
    var markedRows: [ScanRow] {
        self.scan.tally.marked(self.marked)
    }

    var markedKilobytes: Int64 {
        self.scan.tally.markedKilobytes(self.marked)
    }

    func setMarked(_ item: Item, _ isMarked: Bool) {
        self.touched = true
        if isMarked {
            self.marked.insert(item)
        } else {
            self.marked.remove(item)
        }
    }

    /// Ticks the item, or unticks it if it is ticked: Space on its row. One
    /// with nothing to clean stays unticked.
    func toggle(_ item: Item) {
        guard self.scan.tally.live.contains(where: { $0.item == item }) else {
            return
        }

        self.setMarked(item, !self.marked.contains(item))
    }

    /// Ticks everything with something to clean.
    func markAll() {
        self.touched = true
        self.marked = Set(self.scan.tally.live.map(\.item))
    }

    func markNone() {
        self.touched = true
        self.marked = []
    }

    /// A new scan: nothing ticked, and the defaults apply when it is done.
    func reset() {
        self.touched = false
        self.marked = []
        self.partMarks = [:]
    }

    /// The three biggest items that can start ticked do, unless the marks
    /// were changed during the scan.
    func applyDefaults() {
        guard !self.touched else {
            return
        }

        self.marked = Set(self.scan.tally.live.filter(\.canStartTicked).prefix(3).map(\.item))
    }

    /// `item` was cleaned, so it can't be ticked any more.
    func cleaned(_ item: Item) {
        self.marked.remove(item)
    }

    // MARK: Parts

    func markedParts(of item: Item) -> Set<ItemPart> {
        self.partMarks[item] ?? []
    }

    func setMarked(_ part: ItemPart, of item: Item, _ isMarked: Bool) {
        if isMarked {
            self.partMarks[item, default: []].insert(part)
        } else {
            self.partMarks[item]?.remove(part)
        }
    }

    /// Parts wait, ticked or not, while a scan or a clean runs.
    var canTickParts: Bool {
        !self.scan.statusFacts.isScanning && !self.scan.isCleaning
    }

    /// Ticks the part, or unticks it if it is ticked: Space on its line in
    /// the inspector. Waits, as its box does, while a scan or a clean runs.
    func toggle(_ part: ItemPart, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(part, of: item, !self.markedParts(of: item).contains(part))
    }

    /// `parts` of `item` were cleaned, so they can't be ticked any more.
    func cleaned(_ parts: Set<ItemPart>, of item: Item) {
        self.partMarks[item]?.subtract(parts)
    }
}
