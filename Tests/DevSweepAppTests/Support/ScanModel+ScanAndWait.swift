@testable import DevSweepApp

extension ScanModel {
    /// Scans and waits for the items, the extras and Android Studio.
    func scanAndWait() async {
        self.scan()
        let finished = Condition { !self.isScanning && !self.isLoadingExtras && !self.isLoadingAndroid }
        await finished.met(within: .seconds(10))
    }
}
