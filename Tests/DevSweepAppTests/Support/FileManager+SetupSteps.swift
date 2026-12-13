import Foundation

extension FileManager {
    /// Makes the folder at `path`, or stops the run with the error: a test
    /// whose setup failed checks nothing.
    func makeFolder(_ path: String) {
        do {
            try self.createDirectory(atPath: path, withIntermediateDirectories: true)
        } catch {
            preconditionFailure("setup failed: \(error)")
        }
    }
}
