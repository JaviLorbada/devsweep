import Dispatch
import Synchronization
public import System

public enum CleanMode: Sendable, Equatable {
    /// Move to the Trash, so each folder can be put back.
    case trash
    /// Delete for good, like `rm -rf`.
    case delete
}

/// What cleaning one item did.
public struct CleanOutcome: Sendable {
    public struct Removed: Sendable, Equatable {
        /// The resolved path the folder had.
        public var original: String
        /// Where it is now, for `.trash`; nil when it was deleted.
        public var trashed: String?
    }

    public var item: Item
    public var mode: CleanMode
    public var removed: [Removed] = []
    /// Paths left alone because they changed since the scan.
    public var skipped: [String] = []
    /// Paths that could not be fully removed.
    public var failed: [String] = []
    /// Why each of `failed` couldn't go, when the system said: the errno of
    /// the step that failed.
    public var reasons: [String: Errno] = [:]
    /// For simulators and Homebrew: whether simctl or brew reported success.
    public var toolSucceeded: Bool?
    /// The bash script's warnings, without the "<command>: " prefix.
    public var warnings: [String] = []

    /// What one try at one of the item's paths did.
    enum Attempt: Equatable {
        /// Already gone, e.g. inside a folder deleted earlier in this run.
        case gone
        /// Changed since the scan, so left alone.
        case skipped
        case removed(Removed)
        case failed(Errno?)

        var failed: Bool {
            if case .failed = self {
                return true
            }
            return false
        }
    }

    /// Whether everything removed can be put back.
    public var canPutBack: Bool {
        self.mode == .trash && !self.removed.isEmpty && self.removed.allSatisfy { $0.trashed != nil }
    }

    /// Adds what `attempt` did with `path`, with the bash script's warning
    /// when it left the path alone. With `saysWhy`, a failed path's warning
    /// ends with why it couldn't go, when the system said.
    mutating func record(_ attempt: Attempt, of path: String, policy: PathPolicy, saysWhy: Bool) {
        switch attempt {
        case .gone:
            break
        case .skipped:
            self.skipped.append(path)
            self.warnings.append(
                "Skipped \(policy.tilde(path)): it changed since the scan and may now lead outside your home folder.",
            )
        case let .removed(removed):
            self.removed.append(removed)
        case let .failed(reason):
            self.failed.append(path)
            self.reasons[path] = reason
            let warning = self.mode == .delete
                ? "Couldn't fully delete \(policy.tilde(path))"
                : "Couldn't move \(policy.tilde(path)) to the Trash"
            if saysWhy, let reason {
                self.warnings.append("\(warning): \(reason.explanation)")
            } else {
                self.warnings.append(warning)
            }
        }
    }
}

extension Engine {
    /// Cleans one scanned item. Every path is checked again with the policy
    /// right before it goes; one that no longer resolves to the same place is
    /// skipped with a warning. With `retriesFailedRemovals`, each path that
    /// couldn't go is tried once more after the others; the warnings stay in
    /// the paths' order. Simulators go through `simctl delete unavailable`
    /// and Homebrew through `brew cleanup` whatever the mode, since those
    /// tools own their files.
    ///
    /// - Parameter progress: while deleting, the bytes removed so far across
    ///   the item's paths, several times a second, from any thread.
    public func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (Int64) -> Void)? = nil,
    ) async -> CleanOutcome {
        let interval = signposts.clean(result.item, mode: mode)
        defer {
            interval.end()
        }

        var outcome = CleanOutcome(item: result.item, mode: mode)
        let tally = Tally(progress)
        switch result.item {
        case .simulators:
            let succeeded = await tools.simctl.deleteUnavailable()
            outcome.toolSucceeded = succeeded
            if !succeeded {
                outcome.warnings.append("Couldn't delete unavailable simulators.")
            }
        case .homebrew:
            let succeeded = await tools.brew.cleanup()
            outcome.toolSucceeded = succeeded
            if !succeeded {
                outcome.warnings.append("brew cleanup failed. Run it yourself to see why.")
            }
        default:
            var attempts: [CleanOutcome.Attempt] = []
            for path in result.paths {
                let attempt = await self.attempt(path, mode: mode, tally: tally)
                if case let .failed(reason) = attempt {
                    CleanLog().failed(path, of: result.item, mode: mode, reason: reason, try: 1)
                }
                attempts.append(attempt)
            }
            if config.retriesFailedRemovals {
                await self.retry(&attempts, of: result, mode: mode, tally: tally)
            }
            for (path, attempt) in zip(result.paths, attempts) {
                outcome.record(attempt, of: path, policy: policy, saysWhy: config.explainsFailedRemovals)
            }
        }
        return outcome
    }

    /// Tries each path that failed once more, after the item's others: what
    /// held one up, like a folder something was still writing to, has often
    /// passed by then.
    private func retry(
        _ attempts: inout [CleanOutcome.Attempt],
        of result: ItemResult,
        mode: CleanMode,
        tally: Tally,
    ) async {
        for (index, path) in result.paths.enumerated() where attempts[index].failed {
            var attempt = await self.attempt(path, mode: mode, tally: tally)
            // Deleting, a path gone now went with the first try's rest.
            if attempt == .gone, mode == .delete {
                attempt = .removed(.init(original: path, trashed: nil))
            }
            switch attempt {
            case let .failed(reason):
                CleanLog().failed(path, of: result.item, mode: mode, reason: reason, try: 2)
            case .removed:
                CleanLog().recovered(path, of: result.item, mode: mode)
            case .gone,
                 .skipped:
                break
            }
            attempts[index] = attempt
        }
    }

    /// One try at `path`, checked again with the policy first.
    private func attempt(_ path: String, mode: CleanMode, tally: Tally) async -> CleanOutcome.Attempt {
        guard FileSystem.existsOrIsSymlink(path) else {
            return .gone
        }

        // The list holds resolved paths, so any change since the scan
        // (like a folder swapped for a symlink) makes this check fail.
        guard policy.stillSafe(path) else {
            return .skipped
        }

        do {
            switch mode {
            case .delete:
                defer {
                    tally.finishPath()
                }
                try await Self.offPool { [files = dependencies.files] in
                    try files.remove(path, progress: tally.report)
                }
                return .removed(.init(original: path, trashed: nil))
            case .trash:
                return try .removed(.init(original: path, trashed: tools.trash.trash(path)))
            }
        } catch {
            return .failed(Errno(error))
        }
    }

    /// Runs `work` on a GCD thread, so a delete that takes a minute doesn't
    /// hold one of the few threads Swift concurrency runs tasks on.
    private static func offPool(_ work: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try work() })
            }
        }
    }

    /// Moves what a Trash clean removed back where it was. A folder is put
    /// back only when nothing has taken its place and its parent still
    /// resolves to the same folder inside home.
    public func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        var result = PutBackOutcome()
        for removed in outcome.removed {
            guard let trashed = removed.trashed else {
                continue
            }

            let parent = FileSystem.dirname(removed.original)
            let parentIntact = FileSystem.physicalDirectory(parent)
                .map { $0.bytesEqual(parent) && policy.isInsideOrHome($0) } ?? false
            guard parentIntact, !FileSystem.existsOrIsSymlink(removed.original),
                  FileSystem.existsOrIsSymlink(trashed)
            else {
                result.failed.append(removed.original)
                continue
            }

            do {
                try tools.trash.putBack(trashed, to: removed.original)
                result.restored.append(removed.original)
            } catch {
                result.failed.append(removed.original)
            }
        }
        return result
    }
}

/// Adds up the bytes each deleted path reports into one running total.
private final class Tally: Sendable {
    private let progress: (@Sendable (Int64) -> Void)?
    private let bytes = Mutex((finished: Int64(0), current: Int64(0)))

    init(_ progress: (@Sendable (Int64) -> Void)?) {
        self.progress = progress
    }

    @Sendable func report(_ current: Int64) {
        guard let progress else {
            return
        }

        // Threads report out of order now and then; the total only grows,
        // and goes out under the lock so it arrives in order too.
        self.bytes.withLock {
            $0.current = max($0.current, current)
            progress($0.finished + $0.current)
        }
    }

    func finishPath() {
        self.bytes.withLock {
            $0.finished += $0.current
            $0.current = 0
        }
    }
}

public struct PutBackOutcome: Sendable, Equatable {
    public var restored: [String] = []
    public var failed: [String] = []
}
