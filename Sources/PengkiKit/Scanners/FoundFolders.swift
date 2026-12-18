import Synchronization

/// What one name's walk has found so far, and the callers waiting for the
/// rest. Each caller gets every folder, in the order the walk found them,
/// however late it comes.
final class FoundFolders: Sendable {
    private struct State {
        var folders: [String] = []
        var isFinished = false
        var callers: [AsyncStream<String>.Continuation] = []
    }

    private let state = Mutex(State())

    func append(_ folder: String) {
        self.state.withLock { state in
            state.folders.append(folder)
            for caller in state.callers {
                caller.yield(folder)
            }
        }
    }

    func finish() {
        let callers = self.state.withLock { state in
            state.isFinished = true
            defer { state.callers = [] }
            return state.callers
        }
        for caller in callers {
            caller.finish()
        }
    }

    /// What the walk has found so far, then the rest as it finds them.
    func folders(cancelling walk: Task<Void, Never>) -> AsyncStream<String> {
        let (folders, caller) = AsyncStream.makeStream(of: String.self)
        caller.onTermination = { termination in
            if case .cancelled = termination {
                walk.cancel()
            }
        }
        let isFinished = self.state.withLock { state in
            for folder in state.folders {
                caller.yield(folder)
            }
            if !state.isFinished {
                state.callers.append(caller)
            }
            return state.isFinished
        }
        if isFinished {
            caller.finish()
        }
        return folders
    }
}
