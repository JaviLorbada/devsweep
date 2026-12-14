import DevSweepKit

/// A clean as the overview's buttons ask for it.
///
/// `CleaningModel` conforms. `OverviewViewModel` takes it, so its tests see
/// what was asked without anything being cleaned.
@MainActor
protocol Cleaning: AnyObject {
    /// Asks to clean `items`: to quit Xcode first, or to confirm, when needed.
    func requestClean(_ items: [Item]) async
}
