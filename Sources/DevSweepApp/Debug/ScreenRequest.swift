#if DEBUG
import DevSweepKit

/// The screen, selection and chart a debug launch asks for, in
/// `DEVSWEEP_SCREEN`, `DEVSWEEP_SELECT` and `DEVSWEEP_CHART`.
struct ScreenRequest {
    /// `DEVSWEEP_SCREEN`'s names for the screens.
    private static let screens: [String: Screen] = [
        "overview": .overview,
        "xcodes": .xcodeVersions,
        "runtimes": .simulatorRuntimes,
        "simulators": .simulators,
        "android-studios": .androidStudios,
        "android-sdk": .androidSDK,
        "gradle": .gradleCaches,
        "worktrees": .worktrees,
    ]

    let screen: String?
    let selection: String?
    let chart: String?

    init(_ environment: [String: String]) {
        self.screen = environment["DEVSWEEP_SCREEN"]
        self.selection = environment["DEVSWEEP_SELECT"]
        self.chart = environment["DEVSWEEP_CHART"]
    }

    /// Switches to the screen, then selects and picks the chart on it.
    @MainActor
    func show(in app: AppCoordinator) {
        switch self.screen {
        case let name? where Self.screens[name] != nil:
            app.window.screen = Self.screens[name] ?? .overview
        case "blocks":
            app.window.chartStyle = .blocks
        case "scanning":
            app.rewindScan(toMeasured: 5)
        default:
            break
        }
        if let id = self.selection, !id.isEmpty {
            app.select(snapshotID: id)
        }
        switch self.chart {
        case "blocks":
            app.window.chartStyle = .blocks
        case "ring":
            app.window.chartStyle = .ring
        default:
            break
        }
    }
}
#endif
