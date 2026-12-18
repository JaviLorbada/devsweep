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
}
