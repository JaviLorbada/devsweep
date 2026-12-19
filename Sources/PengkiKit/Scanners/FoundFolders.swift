import Synchronization

/// What one walk has found so far, by name, and the callers waiting for the
/// rest. Each caller gets every folder with its name, in the order the walk
/// found them, however late it comes.
final class FoundFolders: Sendable {
    private struct State {
        var folders: [String: [String]] = [:]
        var isFinished = false
        var callers: [(name: String, continuation: AsyncStream<String>.Continuation)] = []
        /// Callers that haven't stopped listening. When the last one stops
        /// before the walk finishes, the walk stops, and no one can join it.
        var listening = 0
        var isStopped = false
    }

    private let state = Mutex(State())

    func append(_ folder: String, named name: String) {
        self.state.withLock { state in
            state.folders[name, default: []].append(folder)
            for caller in state.callers where caller.name == name {
                caller.continuation.yield(folder)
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
            caller.continuation.finish()
        }
    }

    /// What the walk has found called `name` so far, then the rest as it
    /// finds them; nil once the walk has stopped, as every caller had gone.
    func folders(named name: String, cancelling walk: Task<Void, Never>) -> AsyncStream<String>? {
        let (folders, caller) = AsyncStream.makeStream(of: String.self)
        let isFinished: Bool? = self.state.withLock { state in
            guard !state.isStopped else {
                return nil
            }

            for folder in state.folders[name] ?? [] {
                caller.yield(folder)
            }
            if !state.isFinished {
                state.callers.append((name, caller))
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
