import os
import System

/// What a clean writes to the unified log, under the bundle id in the Clean
/// category, about a path that wouldn't go: the item, the try and the errno
/// in the open, and the path private, as the log keeps any string not
/// marked public.
struct CleanLog: Sendable {
    private let logger = Logger(subsystem: ProductInfo.bundleIdentifier, category: "Clean")

    /// `path` couldn't go on try `number`, for `reason` when the system said.
    func failed(_ path: String, of item: Item, mode: CleanMode, reason: Errno?, try number: Int) {
        let verb = mode == .trash ? "trash" : "delete"
        let reason = reason.map { "errno \($0.rawValue), \($0)" } ?? "no errno"
        self.logger.error(
            """
            Couldn't \(verb, privacy: .public) \(path) of \(item.rawValue, privacy: .public) \
            on try \(number, privacy: .public): \(reason, privacy: .public)
            """,
        )
    }

    /// `path` went on its second try.
    func recovered(_ path: String, of item: Item, mode: CleanMode) {
        let verb = mode == .trash ? "Trashed" : "Deleted"
        self.logger.notice("\(verb, privacy: .public) \(path) of \(item.rawValue, privacy: .public) on try 2")
    }
}
