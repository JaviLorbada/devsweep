import Observation
import Testing

/// Something a test waits for while the app works in the background:
/// `await Condition { cleaning.pendingClean != nil }.met()`. It reads
/// observable state, so the wait wakes when that state changes, not on a timer.
@MainActor
struct Condition {
    let isMet: @MainActor () -> Bool

    init(_ isMet: @escaping @MainActor () -> Bool) {
        self.isMet = isMet
    }

    /// Waits until the condition holds. If it hasn't after `timeout`, a
    /// safety net for a stuck test, the wait records an issue at the caller.
    func met(within timeout: Duration = .seconds(30), sourceLocation: SourceLocation = #_sourceLocation) async {
        let isMet = self.isMet
        let waiting = Task { @MainActor in
            for await _ in Observations.untilFinished({ isMet() ? .finish : .next(()) }) {}
        }
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            waiting.cancel()
        }
        await waiting.value
        watchdog.cancel()
        if !isMet() {
            Issue.record("The condition didn't hold within \(timeout).", sourceLocation: sourceLocation)
        }
    }
}
