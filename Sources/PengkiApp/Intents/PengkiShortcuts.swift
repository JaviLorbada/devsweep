import AppIntents

/// The App Shortcuts the system offers with no setup. Each phrase names the
/// app through `.applicationName`, so a development build answers to
/// Pengki Dev. People learn a phrase once it ships: add new ones, and keep
/// the old.
struct PengkiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanIntent(),
            phrases: [
                "Scan with \(.applicationName)",
                "Start a scan in \(.applicationName)",
            ],
            shortTitle: "Scan",
            systemImageName: "magnifyingglass",
        )
        AppShortcut(
            intent: ReclaimableSpaceIntent(),
            phrases: [
                "How much can \(.applicationName) free",
                "Ask \(.applicationName) how much it can free",
            ],
            shortTitle: "Reclaimable Space",
            systemImageName: "chart.pie",
        )
    }
}
