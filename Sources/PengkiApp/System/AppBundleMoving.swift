import Foundation

/// The app's own file, as renaming it sees it: where this copy runs from,
/// whether its folder lets it take a new name, the move, and opening the
/// renamed copy. Live, `FileManager` moves it and a shell opens the renamed
/// copy once this one has quit; tests move folders in a temp folder and keep
/// the relaunches, so none opens anything.
@MainActor
protocol AppBundleMoving {
    /// Where this copy of the app runs from, `/Applications/DevSweep.app`.
    /// It stays the same after a move: the running copy keeps its path.
    var url: URL { get }
    /// Whether `url` can take a new name in its folder: a folder this
    /// person can write to, on a volume that isn't read-only, and not the
    /// read-only copy macOS runs a downloaded app from until it's moved
    /// (App Translocation).
    func canRename(_ url: URL) -> Bool
    func exists(_ url: URL) -> Bool
    /// Moves `url` to `destination`, failing rather than replacing anything
    /// already there.
    func move(_ url: URL, to destination: URL) throws
    /// Opens the app at `url` with `arguments` once this copy has quit;
    /// `inBackground` leaves it behind the app in use, as at login.
    func relaunch(_ url: URL, arguments: [String], inBackground: Bool) throws
}
