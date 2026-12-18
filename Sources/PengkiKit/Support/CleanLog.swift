import os
import System

/// What a clean writes to the unified log, under the bundle id in the Clean
/// category, about a path that wouldn't go: the item and the errno in the
/// open, and the path private, as the log keeps any string not marked
/// public.
struct CleanLog: Sendable {
    private let logger = Logger(subsystem: ProductInfo.bundleIdentifier, category: "Clean")

    /// `path` couldn't go, for `reason` when the system said.
    func failed(_ path: String, of item: Item, mode: CleanMode, reason: Errno?) {
        let verb = mode == .trash ? "trash" : "delete"
        let reason = reason.map { "errno \($0.rawValue), \($0)" } ?? "no errno"
        self.logger.error(
            """
            Couldn't \(verb, privacy: .public) \(path) of \(item.rawValue, privacy: .public): \
            \(reason, privacy: .public)
            """,
        )
    }
}
