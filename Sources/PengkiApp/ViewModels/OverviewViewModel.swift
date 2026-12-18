import Observation
import PengkiKit

/// The overview's own state: the item selected in the chart, the list and
/// the inspector, the status line under its title, and its clean buttons.
@MainActor
@Observable
final class OverviewViewModel {
    /// The item the inspector shows; the chart and the list select it.
    private(set) var selection: Item?
    private let window: any Navigation
    private let scan: any ScanResults
    private let cleaning: any Cleaning
    private let totals: any CleaningTotals
    private let apps: any RunningApps

    init(
        window: any Navigation,
        scan: any ScanResults,
        cleaning: any Cleaning,
        totals: any CleaningTotals,
        apps: any RunningApps,
    ) {
        self.window = window
        self.scan = scan
        self.cleaning = cleaning
        self.totals = totals
        self.apps = apps
    }

    func select(_ item: Item?) {
        self.selection = item
    }

    /// Selects the biggest item of a family, on the overview.
    func pick(_ family: Family) {
        self.window.show(.overview)
        let tally = self.scan.tally
        if let biggest = tally.live.first(where: { $0.item.family == family }) ?? tally.ordered
            .first(where: { $0.item.family == family })
        {
            self.selection = biggest.item
        }
    }

    /// A row's or the inspector's Clean: shows the item in the inspector and
    /// asks to clean it.
    func clean(_ item: Item) async {
        self.selection = item
        await self.cleaning.requestClean([item])
    }

    /// The footer's Clean marked: asks to clean the ticked items.
    func clean(_ items: [Item]) async {
        await self.cleaning.requestClean(items)
    }

    /// The inspector's Clean when parts of `item` are ticked: asks to clean them.
    func cleanMarkedParts(of item: Item) async {
        await self.cleaning.requestCleanParts(of: item)
    }

    /// The inspector's Put Back.
    func putBack(_ item: Item) async {
        await self.cleaning.putBack(item)
    }

    /// Selects the biggest item when nothing is selected, as a scan ends.
    func selectFirstIfNone() {
        if self.selection == nil {
            self.selection = self.scan.tally.ordered.first?.item
        }
    }

    /// The list's rows: while a scan runs, the ones being measured first,
    /// where their counts show without scrolling, by the last scan's size so
    /// they keep their places as they count; then the tally's order, which
    /// is the whole list once the scan is done.
    var rows: [ScanRow] {
        let ordered = self.scan.tally.ordered
        return ordered.filter { $0.state == .measuring } + ordered.filter { $0.state != .measuring }
    }

    /// Beside the list's title: how far the scan has got, or how many items.
    var itemsNote: String {
        StatusText.items(self.scan.statusFacts)
    }

    /// What the scan found, whether Xcode and Simulator are open, and what
    /// this session cleaned.
    var statusLine: String {
        StatusText.overview(
            self.scan.statusFacts,
            runningApps: self.apps.running,
            trashedKilobytes: self.totals.trashedThisSession,
            deletedKilobytes: self.totals.deletedThisSession,
        )
    }

    /// The status line, and for a development build what it was built
    /// from, so an old bundle can't pass for the latest.
    var subtitle: String {
        [self.statusLine, BuildIdentity.current.statusNote].compactMap(\.self).joined(separator: " ")
    }
}
