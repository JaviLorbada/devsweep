/// Something a test waits for while the app works in the background:
/// `await Condition { cleaning.pendingClean != nil }.met()`.
@MainActor
struct Condition {
    let isMet: () -> Bool

    init(_ isMet: @escaping () -> Bool) {
        self.isMet = isMet
    }

    /// Checks every 20 milliseconds until the condition holds or `timeout`
    /// passes, and says whether it held.
    @discardableResult
    func met(within timeout: Duration = .seconds(4)) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !self.isMet() {
            guard clock.now < deadline else {
                return false
            }

            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }
}
