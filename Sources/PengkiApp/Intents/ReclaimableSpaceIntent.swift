import AppIntents
import Foundation

/// How much Pengki can free, from Shortcuts, Spotlight and Siri: the
/// reclaimable total of the scan on show, as the menu bar panel has it,
/// said and returned in bytes for a shortcut to use. It reads the scan and
/// starts nothing, so it runs without bringing the app forward.
///
/// Its name is what saved shortcuts run it by: keep it.
struct ReclaimableSpaceIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Reclaimable Space"
    static let description =
        IntentDescription("Says how much space Pengki's last scan found it can free, without scanning again.")
    static let supportedModes: IntentModes = .background

    @Dependency private var results: any ScanResults

    @MainActor
    func perform() async throws -> some ReturnsValue<Measurement<UnitInformationStorage>> & ProvidesDialog {
        let space = ReclaimableSpace(self.results.tally, self.results.statusFacts)
        return .result(value: space.measurement, dialog: "\(space.sentence)")
    }
}
