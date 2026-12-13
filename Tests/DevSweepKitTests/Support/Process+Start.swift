import Foundation

extension Process {
    /// Runs the process, or stops the run with the error when it can't
    /// launch: a test whose setup failed checks nothing.
    func start() {
        do {
            try self.run()
        } catch {
            preconditionFailure("setup failed: \(error)")
        }
    }
}
