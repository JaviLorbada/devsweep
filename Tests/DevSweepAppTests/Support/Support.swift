import Foundation

/// A temp folder standing in for HOME, removed when the test lets go of it.
final class TemporaryHome: @unchecked Sendable {
    let root: String
    let path: String

    init() {
        let base = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        self.root = (base.hasSuffix("/") ? base : base + "/") + "devsweep-app-tests-\(UUID().uuidString)"
        self.path = "\(self.root)/home"
        must { try FileManager.default.createDirectory(atPath: self.path, withIntermediateDirectories: true) }
    }

    deinit {
        precondition(root.contains("/devsweep-app-tests-"), "refusing to remove \(root)")
        try? FileManager.default.removeItem(atPath: root)
    }
}

/// Test setup that must not fail: a failure stops the run with the error.
func must<T>(_ body: () throws -> T, file: StaticString = #file, line: UInt = #line) -> T {
    do {
        return try body()
    } catch {
        preconditionFailure("setup failed: \(error)", file: file, line: line)
    }
}

/// Waits, up to about four seconds, for `condition`.
@MainActor
func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        try? await Task.sleep(for: .milliseconds(20))
    }
}
