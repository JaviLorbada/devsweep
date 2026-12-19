import Foundation
import Observation
import ServiceManagement
import Synchronization
@testable import PengkiApp

// The kit's clean results have no public initializers: only the kit makes
// them. The fake cleaner makes them as the kit would.
@testable import PengkiKit

// MARK: The models, as the protocols show them

/// What a scan found, as a test sets it: rows, all measured, and the facts
/// the status lines are written from.
@MainActor
final class FakeScanResults: ScanResults {
    var tally: Tally
    var statusFacts = StatusText.Facts()
    var isCleaning = false

    init(_ results: [ItemResult] = []) {
        self.tally = Tally(measured: results)
    }

    /// The sample data's home, `/Users/someone`, as `~`.
    func tilde(_ path: String) -> String {
        path.hasPrefix("/Users/someone/") ? "~" + path.dropFirst("/Users/someone".count) : path
    }
}

/// What a scan listed, as a test sets it. simctl and git remove what they
/// are asked to unless `removes` is false; either way, what was asked is kept,
/// a simulator's with its action.
@MainActor
final class FakeListings: Listings {
    var extras: Extras?
    var android: AndroidReport?
    var isLoadingExtras = false
    var isLoadingAndroid = false
    var policy: PathPolicy?
    var removes = true
    private(set) var askedToRemove: [String] = []

    init(extras: Extras? = nil, android: AndroidReport? = nil) {
        self.extras = extras
        self.android = android
    }

    func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool {
        self.askedToRemove.append(runtime.id)
        if self.removes {
            self.extras?.runtimes.removeAll { $0.id == runtime.id }
        }
        return self.removes
    }

    func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Bool {
        self.askedToRemove += simulators.map { "\(action.rawValue) \($0.id)" }
        if self.removes, action == .delete, let extras = self.extras {
            self.extras = Extras(
                xcodes: extras.xcodes,
                runtimes: extras.runtimes,
                worktrees: extras.worktrees,
                simulators: extras.simulators.filter { !simulators.contains($0) },
            )
        }
        return self.removes
    }

    func removeWorktree(_ worktree: GitWorktree) async -> Bool {
        self.askedToRemove.append(worktree.path)
        if self.removes {
            self.extras?.worktrees.removeAll { $0.path == worktree.path }
        }
        return self.removes
    }
}

/// The scan's rows as a test sets them, changed the way `ScanModel` changes
/// them, with a fake cleaner behind them. `cleansBegun` counts the cleans
/// and put backs that took the rows; the cleaner never touches the disk.
/// The flow tests clean for real, on a fake home.
@MainActor
@Observable
final class FakeScanRows: ScanRows {
    var rows: [Item: ScanRow]
    var isScanning = false
    private(set) var isCleaning = false
    private(set) var cleansBegun = 0
    private(set) var warnings: [String] = []
    let cleaner: FakeCleaner

    init(_ results: [ItemResult], cleaner: FakeCleaner = FakeCleaner()) {
        self.rows = [Item: ScanRow](measured: results)
        self.cleaner = cleaner
    }

    func beginCleaning() -> (any Cleaner)? {
        guard !self.isScanning, !self.isCleaning else {
            return nil
        }

        self.isCleaning = true
        self.cleansBegun += 1
        return self.cleaner
    }

    func endCleaning(warnings: [String]) {
        self.isCleaning = false
        self.warnings += warnings
    }

    func startCleaning(_ item: Item, kilobytes: Int64?) {
        self.rows[item]?.state = .cleaning
        self.rows[item]?.cleaningKilobytes = kilobytes
    }

    func cleaningProgress(_ item: Item, removedBytes: Int64) {
        self.rows[item]?.removedBytes = removedBytes
    }

    func finishCleaning(_ item: Item, outcome: CleanOutcome?) {
        self.rows[item]?.removedBytes = 0
        self.rows[item]?.state = outcome == nil ? .measured : .cleaned
        self.rows[item]?.outcome = outcome
    }

    func finishCleaningParts(_ item: Item, left: ItemResult) {
        self.rows[item]?.removedBytes = 0
        self.rows[item]?.result = left
        self.rows[item]?.state = .measured
        self.rows[item]?.cleaningKilobytes = nil
    }

    func putBack(_ item: Item) {
        self.rows[item]?.state = .measured
        self.rows[item]?.outcome = nil
    }

    func putBackParts(_ item: Item, whole: ItemResult) {
        self.rows[item]?.result = whole
    }

    func tilde(_ path: String) -> String {
        path
    }
}

/// Cleans without touching the disk: each folder it is asked for goes, to a
/// made-up Trash or for good as asked, unless the test lists it in
/// `failing`. Put Back brings back whatever went to the Trash. It records
/// the items it cleaned and how many put backs it was asked for.
final class FakeCleaner: Cleaner, @unchecked Sendable {
    private let state = Mutex<(cleaned: [Item], putBacks: Int)>(([], 0))
    private let failing: Set<String>

    init(failing: Set<String> = []) {
        self.failing = failing
    }

    var cleaned: [Item] {
        self.state.withLock { $0.cleaned }
    }

    var putBacks: Int {
        self.state.withLock { $0.putBacks }
    }

    func clean(_ result: ItemResult, mode: CleanMode, progress: (@Sendable (Int64) -> Void)?) async -> CleanOutcome {
        self.state.withLock { $0.cleaned.append(result.item) }
        progress?(result.kilobytes * 1024)
        return self.removing(result.paths, of: result.item, mode: mode)
    }

    func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (Int64) -> Void)?,
    ) async -> PartsCleanOutcome {
        self.state.withLock { $0.cleaned.append(result.item) }
        var paths: [ItemPart: [String]] = [:]
        for part in parts {
            switch part {
            case let .folder(folder):
                paths[part] = [folder]
            default:
                paths[part] = ["/fake/\(result.item.rawValue)/\(part)"]
            }
        }
        return PartsCleanOutcome(
            outcome: self.removing(paths.values.flatMap(\.self), of: result.item, mode: mode),
            paths: paths,
        )
    }

    func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        self.state.withLock { $0.putBacks += 1 }
        return PutBackOutcome(restored: outcome.removed.filter { $0.trashed != nil }.map(\.original), failed: [])
    }

    private func removing(_ folders: [String], of item: Item, mode: CleanMode) -> CleanOutcome {
        var outcome = CleanOutcome(item: item, mode: mode)
        for folder in folders {
            if self.failing.contains(folder) {
                outcome.failed.append(folder)
                outcome.warnings.append("Couldn't remove \(folder).")
            } else {
                outcome.removed.append(.init(original: folder, trashed: mode == .trash ? "/Trash/\(folder)" : nil))
            }
        }
        return outcome
    }
}

/// What is ticked, as a test sets it.
@MainActor
final class FakeMarking: Marking {
    var parts: [Item: Set<ItemPart>] = [:]
    var canTickParts = true
    private(set) var cleanedItems: [Item] = []

    func markedParts(of item: Item) -> Set<ItemPart> {
        self.parts[item] ?? []
    }

    func setMarked(_ part: ItemPart, of item: Item, _ isMarked: Bool) {
        if isMarked {
            self.parts[item, default: []].insert(part)
        } else {
            self.parts[item]?.remove(part)
        }
    }

    func toggle(_ part: ItemPart, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(part, of: item, !self.markedParts(of: item).contains(part))
    }

    func cleaned(_ item: Item) {
        self.cleanedItems.append(item)
    }

    func cleaned(_ parts: Set<ItemPart>, of item: Item) {
        self.parts[item]?.subtract(parts)
    }
}

/// Xcode and Simulator as the model sees them: open as a test says, and
/// quitting when asked unless `quits` is false. Quitting records what was asked.
@MainActor
final class FakeRunningApps: RunningApps {
    /// Settable, so a test can open Xcode between a question and its answer.
    var running: Set<DeveloperApp>
    var onRefresh: (() -> Void)?
    private(set) var askedToQuit: [[DeveloperApp]] = []
    private let quits: Bool

    init(_ running: Set<DeveloperApp> = [], quits: Bool = true) {
        self.running = running
        self.quits = quits
    }

    func refresh() async {
        self.onRefresh?()
    }

    func quit(_ apps: [DeveloperApp]) async -> Bool {
        self.askedToQuit.append(apps)
        if self.quits {
            self.running.subtract(apps)
        }
        return self.quits
    }
}

/// The scan as Scan Now sees it, as a test sets it. Starting one counts it,
/// and nothing is scanned.
@MainActor
final class FakeScanning: Scanning {
    var isScanning = false
    var canScanOrStop = true
    private(set) var scans = 0
    func scan() { self.scans += 1 }
}

/// Check for Updates… as a test sets it. Checking and installing count
/// themselves, and nothing asks the network.
@MainActor
final class FakeUpdateChecking: UpdateChecking {
    var isAvailable = true
    var canCheck = true
    var waitingUpdate: WaitingUpdate?
    private(set) var checks = 0
    private(set) var installs = 0
    func checkForUpdates() { self.checks += 1 }
    func installUpdate() { self.installs += 1 }
}

/// A clean as the overview asks for it. Asking and putting back record what
/// was asked, and nothing is cleaned.
@MainActor
final class FakeCleaning: Cleaning {
    private(set) var requests: [[Item]] = []
    private(set) var partsRequests: [Item] = []
    private(set) var putBacks: [Item] = []

    func requestClean(_ items: [Item]) async {
        self.requests.append(items)
    }

    func requestCleanParts(of item: Item) async {
        self.partsRequests.append(item)
    }

    func putBack(_ item: Item) async {
        self.putBacks.append(item)
    }
}

/// This session's totals, as a test sets them.
@MainActor
final class FakeCleaningTotals: CleaningTotals {
    var trashedThisSession: Int64 = 0
    var deletedThisSession: Int64 = 0
}

/// The screen on show, as a test sets it.
@MainActor
final class FakeNavigation: Navigation {
    var screen: Screen

    init(_ screen: Screen = .overview) {
        self.screen = screen
    }

    func show(_ screen: Screen) {
        self.screen = screen
    }
}

// MARK: macOS, as the app's seams show it

/// Xcode and Simulator as macOS reports them, for the running apps model and
/// the whole app: which run, and whether asking them to quit works.
/// Quitting records what was asked.
final class FakeDeveloperApps: RunningAppsChecking, AppQuitting, @unchecked Sendable {
    private let state: Mutex<(running: Set<DeveloperApp>, quits: Bool, asked: [[DeveloperApp]])>

    init(running: Set<DeveloperApp> = [], quits: Bool = true) {
        self.state = Mutex((running, quits, []))
    }

    var asked: [[DeveloperApp]] {
        self.state.withLock { $0.asked }
    }

    func isRunning(_ app: DeveloperApp) async -> Bool {
        self.state.withLock { $0.running.contains(app) }
    }

    func quit(_ apps: [DeveloperApp]) async -> Bool {
        self.state.withLock { state in
            state.asked.append(apps)
            if state.quits {
                state.running.subtract(apps)
            }
            return state.quits
        }
    }
}

/// The Dock as a test sees it: each time the app was put in it, true, or
/// taken out of it, false. The test runner's own icon never changes.
@MainActor
@Observable
final class FakeDockIcon: DockIconShowing {
    private(set) var changes: [Bool] = []
    func setShown(_ shown: Bool) { self.changes.append(shown) }
}

/// The app itself as a test sees it: how often it was brought to the front,
/// and whether it was asked to quit. The test runner does neither.
@MainActor
final class FakeActivator: AppActivating {
    private(set) var activations = 0
    private(set) var terminated = false
    func activate() { self.activations += 1 }
    func terminate() { self.terminated = true }
}

/// The active Space as a test changes it. The Mac's own never changes.
@MainActor
final class FakeActiveSpace: ActiveSpaceObserving {
    var onChange: (@MainActor () -> Void)?

    /// Switches to another Space, as Control-arrow would.
    func change() {
        self.onChange?()
    }
}

/// Login Items as a test sets them: the status macOS reports, what
/// registering leaves, and an error for macOS refusing. Registering and
/// unregistering change the status as macOS would, and are kept: true for
/// each register, false for each unregister. Nothing reaches the real
/// Login Items.
@MainActor
final class FakeLoginItem: LoginItemRegistering {
    /// Never registered, macOS reports not found, a bundle or not.
    var status = SMAppService.Status.notFound
    var registeredStatus = SMAppService.Status.enabled
    var refusal: (any Error)?
    private(set) var asked: [Bool] = []
    private(set) var openedLoginItems = 0

    func register() throws {
        self.asked.append(true)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = self.registeredStatus
    }

    func unregister() throws {
        self.asked.append(false)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = .notRegistered
    }

    func openLoginItems() { self.openedLoginItems += 1 }
}

/// The app's own file as a test sets it: a folder in the temp folder for
/// the bundle, whether its folder takes a new name, and errors for a move or
/// a relaunch macOS refuses. Moves are real, inside the temp folder;
/// relaunches are kept, so none opens anything.
@MainActor
final class FakeAppBundle: AppBundleMoving {
    struct Relaunch: Equatable {
        let url: URL
        let arguments: [String]
        let inBackground: Bool
    }

    let url: URL
    var renamable = true
    var moveRefusal: (any Error)?
    var relaunchRefusal: (any Error)?
    private(set) var relaunches: [Relaunch] = []

    /// Makes the bundle's folder at `url`.
    init(url: URL) {
        self.url = url
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func canRename(_: URL) -> Bool { self.renamable }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) }

    func move(_ url: URL, to destination: URL) throws {
        if let moveRefusal = self.moveRefusal {
            throw moveRefusal
        }

        try FileManager.default.moveItem(at: url, to: destination)
    }

    func relaunch(_ url: URL, arguments: [String], inBackground: Bool) throws {
        if let relaunchRefusal = self.relaunchRefusal {
            throw relaunchRefusal
        }

        self.relaunches.append(Relaunch(url: url, arguments: arguments, inBackground: inBackground))
    }
}

/// Keeps what would have been posted.
final class RecordingPoster: NotificationPoster {
    let posted = Mutex<[String]>([])
    func post(title: String, body: String) async { self.posted.withLock { $0.append(title) } }
}

/// Keeps the links it was asked to open, and opens no browser.
@MainActor
final class RecordingLinkOpener: LinkOpening {
    private(set) var opened: [URL] = []
    func open(_ url: URL) { self.opened.append(url) }
}

/// Sparkle as a test sets it: what it can do and how it is set, the checks
/// asked of it, the updates its scheduled checks find, and Sparkle's own
/// windows changing its settings. It never asks the network.
@MainActor
final class FakeUpdater: AppUpdating {
    var canCheckForUpdates = true
    var checksAutomatically = false
    var downloadsAutomatically = false
    private(set) var waitingUpdate: WaitingUpdate?
    var canRemindGently: (@MainActor () -> Bool)?
    var onChange: (@MainActor () -> Void)?
    private(set) var checks = 0
    private(set) var installs = 0

    func checkForUpdates() {
        self.checks += 1
    }

    func installUpdate() {
        self.installs += 1
    }

    /// A check starts or ends, and Check for Updates… follows.
    func setCanCheck(_ canCheck: Bool) {
        self.canCheckForUpdates = canCheck
        self.onChange?()
    }

    /// The answer to Sparkle's question on the second launch, or to its
    /// update window's checkbox.
    func answer(checks: Bool, downloads: Bool) {
        self.checksAutomatically = checks
        self.downloadsAutomatically = downloads
        self.onChange?()
    }

    /// A scheduled check finds an update that waits for the person, Sparkle
    /// downloads it, or they look at it.
    func setWaitingUpdate(_ update: WaitingUpdate?) {
        self.waitingUpdate = update
        self.onChange?()
    }
}
