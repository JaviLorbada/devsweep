#if DEBUG
import DevSweepKit

/// The screens `DEVSWEEP_SNAPSHOT_SCREEN` names.
enum SnapshotScreen: String {
    case overview
    case scanning
    case blocks
    case runtimes
    case xcodes
    case about
    case menubar
    case removeRuntime = "remove-runtime"
    case cleaned
    case putback

    /// Sets the models up as the screen shows them.
    @MainActor
    func prepare(in app: AppCoordinator) async {
        switch self {
        case .blocks:
            app.window.chartStyle = .blocks
        case .runtimes,
             .removeRuntime:
            // Shows the removal sheet only; nothing here presses Remove.
            app.window.screen = .simulatorRuntimes
        case .xcodes:
            app.window.screen = .xcodeVersions
        case .scanning:
            app.rewindScan(toMeasured: 5)
        case .cleaned,
             .putback:
            // The confirmed step directly: never the quit prompt, which would
            // ask the real Xcode to quit.
            await app.cleaning.confirmClean(PendingClean(
                items: app.marks.markedRows.map(\.item),
                stage: .confirm,
            ))
            app.cleaning.dismissCleanNotice()
            if self == .putback {
                await app.cleaning.putBack(.swiftpmCache)
                app.overview.select(.swiftpmCache)
            }
        case .overview,
             .about,
             .menubar:
            break
        }
    }
}
#endif
