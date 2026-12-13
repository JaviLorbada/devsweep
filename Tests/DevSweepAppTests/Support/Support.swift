import Foundation

/// A temp folder standing in for HOME, removed when the test lets go of it.
final class TemporaryHome: @unchecked Sendable {
    let root: String
    let path: String

    init() {
        let base = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        self.root = (base.hasSuffix("/") ? base : base + "/") + "devsweep-app-tests-\(UUID().uuidString)"
        self.path = "\(self.root)/home"
        FileManager.default.makeFolder(self.path)
    }

    deinit {
        precondition(root.contains("/devsweep-app-tests-"), "refusing to remove \(root)")
        try? FileManager.default.removeItem(atPath: root)
    }
}

/// Waits, up to about four seconds, for `condition`.
@MainActor
func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        try? await Task.sleep(for: .milliseconds(20))
    }
}
