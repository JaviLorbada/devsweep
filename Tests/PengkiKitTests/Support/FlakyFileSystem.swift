import Foundation
import Synchronization
import System
@testable import PengkiKit

/// The disk as it is, except that removing a path in `failing` throws its
/// errno the first `times` tries, as when something holds it up for a
/// moment. Every try is written down.
final class FlakyFileSystem: FileSystemAccess {
    let tries = Mutex<[String]>([])
    private let failing: [String: Errno]
    private let times: Int
    private let disk = LiveFileSystem()

    init(failing: [String: Errno], times: Int = 1) {
        self.failing = failing
        self.times = times
    }

    func childNames(_ directory: String) -> [String] {
        self.disk.childNames(directory)
    }

    func isDirectory(_ path: String) -> Bool {
        self.disk.isDirectory(path)
    }

    func isSymlink(_ path: String) -> Bool {
        self.disk.isSymlink(path)
    }

    func exists(_ path: String) -> Bool {
        self.disk.exists(path)
    }

    func modificationTime(_ path: String) -> Int {
        self.disk.modificationTime(path)
    }

    func contents(of path: String) -> Data? {
        self.disk.contents(of: path)
    }

    func remove(_ path: String, progress: @escaping @Sendable (Int64) -> Void) throws {
        let tried = self.tries.withLock {
            $0.append(path)
            return $0.count { $0 == path }
        }
        if let error = self.failing[path], tried <= self.times {
            throw error
        }

        try self.disk.remove(path, progress: progress)
    }
}
