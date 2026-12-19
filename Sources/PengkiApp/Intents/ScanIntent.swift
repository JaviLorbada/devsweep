import AppIntents

/// Scan, from Shortcuts, Spotlight and Siri: the system brings the app to
/// the front, the window opens on the overview, and a scan starts, as Scan
/// Now's does. While a scan runs, the window shows that one; while a clean
/// runs, none starts, as in the window.
///
/// Its name is what saved shortcuts run it by: keep it.
struct ScanIntent: AppIntent {
    static let title: LocalizedStringResource = "Scan"
    static let description = IntentDescription("Opens Pengki on its overview and scans for what it can clean.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Dependency private var scan: any Scanning
    @Dependency private var navigation: any Navigation

    @MainActor
    func perform() async throws -> some IntentResult {
        self.navigation.open(.overview)
        self.scan.scan()
        return .result()
    }
}
