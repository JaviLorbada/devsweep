import Foundation

/// The file system steps of a test's setup. A test whose setup failed checks
/// nothing, so a failed step stops the run with the error.
extension FileManager {
    func makeFolder(_ path: String) {
        self.setUp {
            try self.createDirectory(atPath: path, withIntermediateDirectories: true)
        }
    }

    func makeLink(_ path: String, to target: String) {
        self.setUp {
            try self.createSymbolicLink(atPath: path, withDestinationPath: target)
        }
    }

    func move(_ path: String, to destination: String) {
        self.setUp {
            try self.moveItem(atPath: path, toPath: destination)
        }
    }

    private func setUp(_ step: () throws -> Void) {
        do {
            try step()
        } catch {
            preconditionFailure("setup failed: \(error)")
        }
    }
}
