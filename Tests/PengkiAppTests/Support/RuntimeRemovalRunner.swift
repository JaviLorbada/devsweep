import Foundation
import Observation
import PengkiKit

/// Lets a test control when removal returns, without ever running simctl.
@MainActor
@Observable
final class RuntimeRemovalRunner: ProcessRunning {
    var remove: () async -> Bool = { true }
    private(set) var removalCount = 0
    private(set) var listingCount = 0

    nonisolated func locate(_ name: String) -> String? {
        name
    }

    func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        switch Array(arguments.prefix(3)) {
        case ["simctl", "runtime", "delete"]:
            self.removalCount += 1
            return await ProcessOutput(status: self.remove() ? 0 : 1)
        case ["simctl", "runtime", "list"]:
            self.listingCount += 1
            return ProcessOutput(status: 0, standardOutput: Data("{}".utf8))
        default:
            return nil
        }
    }
}
