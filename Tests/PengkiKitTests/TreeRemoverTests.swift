import Darwin
import Synchronization
import System
import Testing
@testable import PengkiKit

@Suite("Deleting a folder")
struct TreeRemoverTests {
    /// What `du` counts for the files under `path`, in bytes: their
    /// allocated blocks, which the removal reports as it goes.
    private func allocatedBytes(under path: String) -> Int64 {
        var bytes: Int64 = 0
        FileTree.walk(path) { entry in
            if entry.kind == .other, let status = entry.status {
                bytes += Int64(status.st_blocks) * 512
            }
            return .proceed
        }
        return bytes
    }

    @Test
    func `removes nested folders, hidden files and a folder of more files than one thread takes`() throws {
        let home = FakeHome()
        let tree = home.outside("DerivedData")
        home.writeZeros("\(tree)/Project-abc/Build/Intermediates.noindex/App.build/File.o", kilobytes: 64)
        home.write("\(tree)/.hidden", "x")
        home.mkdir("\(tree)/Empty/Inside")
        // Three threads' worth of files in one folder, like the compilation cache.
        for index in 0..<1300 {
            home.write("\(tree)/CompilationCache.noindex/generic/v1.1/\(index)", "blob \(index)")
        }
        let expected = self.allocatedBytes(under: tree)
        let reported = Mutex<Int64>(0)

        try TreeRemover().remove(tree) { bytes in reported.withLock { $0 = max($0, bytes) } }
        #expect(!home.exists(tree))
        #expect(home.exists(home.outside("")), "the folder above stays")
        #expect(reported.withLock { $0 } == expected)
    }

    @Test
    func `removes a symlink inside without following it`() throws {
        let home = FakeHome()
        let tree = home.outside("cache")
        let target = home.fill(home.outside("elsewhere"))
        home.fill("\(tree)/real")
        home.symlink(target, at: "\(tree)/real/to-folder")
        home.symlink("\(target)/file", at: "\(tree)/to-file")

        try TreeRemover().remove(tree)
        #expect(!home.exists(tree))
        #expect(home.isFile("\(target)/file"))
    }

    @Test
    func `a folder that is itself a symlink goes as a link, and what it points to stays`() throws {
        let home = FakeHome()
        let target = home.fill(home.outside("elsewhere"))
        let link = home.outside("link")
        home.symlink(target, at: link)

        try TreeRemover().remove(link)
        #expect(!home.exists(link))
        #expect(home.isFile("\(target)/file"))
    }

    @Test
    func `a file goes too`() throws {
        let home = FakeHome()
        let file = home.outside("file")
        home.write(file, "data")

        try TreeRemover().remove(file)
        #expect(!home.exists(file))
    }

    @Test
    func `says why when it can't remove everything, and leaves the rest`() {
        let home = FakeHome()
        let tree = home.outside("cache")
        home.fill("\(tree)/open")
        let locked = home.fill("\(tree)/locked")
        unsafe chmod(locked, 0o555)
        defer { unsafe chmod(locked, 0o755) }

        #expect(throws: Errno.permissionDenied) { try TreeRemover().remove(tree) }
        #expect(home.isFile("\(locked)/file"))
        #expect(!home.exists("\(tree)/open"))
        // FileManager can't either; the walk's errno says why.
        #expect(throws: Errno.permissionDenied) { try LiveFileSystem().remove(tree) { _ in } }
    }

    @Test
    func `cleaning reports the bytes deleted across an item's folders, never going back`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.writeZeros(home.path("Library/Caches/CocoaPods/a"), kilobytes: 256)
        home.writeZeros(home.path("Library/Caches/Sourcery/b"), kilobytes: 128)
        let expected = self.allocatedBytes(under: home.path("Library/Caches"))
        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.toolCaches))
        let reports = Mutex<[Int64]>([])

        let outcome = await engine.clean(result, mode: .delete) { bytes in reports.withLock { $0.append(bytes) } }
        #expect(outcome.removed.count == 2)
        let seen = reports.withLock { $0 }
        #expect(seen.last == expected)
        #expect(seen == seen.sorted())
    }
}
