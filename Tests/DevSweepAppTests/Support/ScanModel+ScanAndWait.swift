@testable import DevSweepApp

extension ScanModel {
    /// Scans and waits for the items, the extras and Android Studio.
    func scanAndWait() async {
        self.scan()
        for _ in 0..<200 where self.isScanning || self.isLoadingExtras || self.isLoadingAndroid {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}
