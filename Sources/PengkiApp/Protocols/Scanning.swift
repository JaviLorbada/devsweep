/// The scan as a button outside the window sees it: whether one runs,
/// whether the window's scan control is available, and starting a scan.
///
/// `ScanModel` conforms. `MenuBarViewModel` takes it, so its tests start
/// scans on a fake that only counts them; `ScanIntent` starts one.
/// `Sendable` because an App Intent, which isn't on the main actor, keeps it.
@MainActor
protocol Scanning: AnyObject, Sendable {
    var isScanning: Bool { get }
    var canScanOrStop: Bool { get }
    func scan()
}
