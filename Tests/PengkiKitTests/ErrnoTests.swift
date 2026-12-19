import Foundation
import System
import Testing
@testable import PengkiKit

@Suite("The errno behind an error")
struct ErrnoTests {
    @Test
    func `is read from inside a FileManager error`() throws {
        let home = FakeHome()
        let folder = home.fill(home.outside("locked"))
        unsafe chmod(folder, 0o555)
        defer { unsafe chmod(folder, 0o755) }

        let error = try #require(throws: (any Error).self) {
            try FileManager.default.removeItem(atPath: "\(folder)/file")
        }
        #expect(Errno(error) == .permissionDenied)
    }

    @Test
    func `is the error itself, or none`() {
        #expect(Errno(Errno.tooManyOpenFiles) == .tooManyOpenFiles)
        #expect(Errno(CocoaError(.fileReadUnknown)) == nil)
    }

    @Test
    func `says in plain words why a folder couldn't go`() {
        #expect(Errno.directoryNotEmpty.explanation == "something was still writing to it")
        #expect(Errno.tooManyOpenFilesInSystem.explanation == "too many files were open at once")
    }

    @Test
    func `with no words of its own, gives the system's, mid-sentence`() {
        #expect(Errno.timedOut.explanation == "operation timed out")
    }
}
