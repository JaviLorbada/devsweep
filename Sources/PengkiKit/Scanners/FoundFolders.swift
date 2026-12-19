import Synchronization

/// What one name's walk has found so far, and the callers waiting for the
/// rest. Each caller gets every folder, in the order the walk found them,
/// however late it comes.
final class FoundFolders: Sendable {
    private struct State {
        var folders: [String] = []
        var isFinished = false
        var callers: [AsyncStream<String>.Continuation] = []
        /// Callers that haven't stopped listening. When the last one stops
        /// before the walk finishes, the walk stops, and no one can join it.
        var listening = 0
        var isStopped = false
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

    /// What the walk has found so far, then the rest as it finds them; nil
    /// once the walk has stopped, as every caller had gone.
    func folders(cancelling walk: Task<Void, Never>) -> AsyncStream<String>? {
        let (folders, caller) = AsyncStream.makeStream(of: String.self)
        let isFinished: Bool? = self.state.withLock { state in
            guard !state.isStopped else {
                return nil
            }

            for folder in state.folders {
                caller.yield(folder)
            }
            if !state.isFinished {
                state.callers.append(caller)
                state.listening += 1
                caller.onTermination = { termination in
                    if case .cancelled = termination, self.stopListening() {
                        walk.cancel()
                    }
                }
            }
            return state.isFinished
        }
        guard let isFinished else {
            return nil
        }

        if isFinished {
            caller.finish()
        }
        return folders
    }

    /// Whether the caller that stopped was the last one listening to a walk
    /// still going, so the walk can stop.
    private func stopListening() -> Bool {
        self.state.withLock { state in
            state.listening -= 1
            guard state.listening == 0, !state.isFinished else {
                return false
            }

            state.isStopped = true
            return true
        }
    }
}
