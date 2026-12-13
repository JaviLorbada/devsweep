import Testing // swiftlint:disable:this unused_import - the tests don't build without it
@testable import DevSweepApp

extension ScanModel {
    /// Scans and waits for the scan to end: the items, the extras, Android
    /// Studio and every callback.
    func scanAndWait() async {
        self.scan()
        await Condition { !self.isScanTaskRunning }.met()
    }
}
