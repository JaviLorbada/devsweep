/// Something a test waits for while the app works in the background:
/// `await Condition { cleaning.pendingClean != nil }.met()`.
@MainActor
struct Condition {
    let isMet: () -> Bool

    init(_ isMet: @escaping () -> Bool) {
        self.isMet = isMet
    }

    /// Checks every 20 milliseconds, for about `timeout`, and says whether
    /// the condition held. It counts checks, not clock time: when other
    /// tests keep the main actor busy, the wait stretches instead of running
    /// out before the work it waits for gets a turn.
    @discardableResult
    func met(within timeout: Duration = .seconds(4)) async -> Bool {
        let interval = Duration.milliseconds(20)
        var checksLeft = Int(timeout / interval)
        while !self.isMet() {
            guard checksLeft > 0 else {
                return false
            }

            checksLeft -= 1
            try? await Task.sleep(for: interval)
        }
        return true
    }
}
