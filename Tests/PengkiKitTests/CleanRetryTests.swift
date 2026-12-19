import Synchronization
import System
import Testing
@testable import PengkiKit

@Suite("Trying a folder again")
struct CleanRetryTests {
    /// A cache folder in the fake home, by the resolved path a scan lists.
    private func cache(_ name: String, in home: FakeHome) throws -> String {
        try #require(FileSystem.physicalDirectory(home.fill(home.path("Library/Caches/\(name)"))))
    }

    /// The tool caches item, its folders in the order the scan lists them.
    private func scanned(_ mac: FakeMac, files: FlakyFileSystem) async throws -> (Engine, ItemResult) {
        let home = mac.home
        let config = ScanConfig.fromEnvironment(home.environment)
        let engine = try Engine(config: config, dependencies: Dependencies(tools: mac.tools.tools, files: files))
        let result = try #require(await engine.scan().collected().result(.toolCaches))
        try #require(result.paths.count == 2)
        return (engine, result)
    }

    @Test
    func `a folder that fails once goes on a second try, after the item's others`() async throws {
        let mac = FakeMac()
        let cocoaPods = try self.cache("CocoaPods", in: mac.home)
        let sourcery = try self.cache("Sourcery", in: mac.home)
        let files = FlakyFileSystem(failing: [cocoaPods: .tooManyOpenFiles])
        let (engine, result) = try await self.scanned(mac, files: files)

        let outcome = await engine.clean(result, mode: .delete)
        #expect(files.tries.withLock { $0 } == [cocoaPods, sourcery, cocoaPods])
        #expect(Set(outcome.removed.map(\.original)) == Set(result.paths))
        #expect(outcome.failed.isEmpty)
        #expect(outcome.warnings.isEmpty)
        #expect(!mac.home.exists(cocoaPods))
    }

    @Test
    func `folders that fail twice are left alone with their errno, and why, in the paths' order`() async throws {
        let mac = FakeMac()
        let paths = try ["CocoaPods", "Sourcery"].map { try self.cache($0, in: mac.home) }
        let files = FlakyFileSystem(failing: [paths[0]: .permissionDenied, paths[1]: .notPermitted], times: 2)
        let (engine, result) = try await self.scanned(mac, files: files)

        let outcome = await engine.clean(result, mode: .delete)
        #expect(files.tries.withLock { $0 } == result.paths + result.paths)
        #expect(outcome.failed == result.paths)
        #expect(outcome.reasons == [paths[0]: .permissionDenied, paths[1]: .notPermitted])
        let tilde = engine.policy.tilde
        #expect(outcome.warnings == [
            "Couldn't fully delete \(tilde(paths[0])): some of it is read-only or belongs to another user",
            "Couldn't fully delete \(tilde(paths[1])): some of it is locked or protected by macOS",
        ])
    }

    @Test
    func `run as devclean, a folder that fails once is left alone, with the script's warning`() async throws {
        let mac = FakeMac()
        let cocoaPods = try self.cache("CocoaPods", in: mac.home)
        let files = FlakyFileSystem(failing: [cocoaPods: .tooManyOpenFiles])

        let run = await mac.devclean("--run", "--yes", files: files)
        #expect(run.status == 0)
        // The fake home's /var is a symlink to /private/var, so the script's
        // `tilde` leaves the resolved path whole.
        #expect(run.standardError == "devclean: Couldn't fully delete \(cocoaPods)\n")
        #expect(files.tries.withLock { $0 } == [cocoaPods])
        #expect(mac.home.exists(cocoaPods))
    }

    @Test
    func `only the original script's name turns the second try and the reasons off`() {
        let environment = FakeHome().environment
        let product = ScanConfig.fromEnvironment(environment, command: .product)
        let original = ScanConfig.fromEnvironment(environment, command: .original)
        #expect(product.retriesFailedRemovals && product.explainsFailedRemovals)
        #expect(!original.retriesFailedRemovals && !original.explainsFailedRemovals)
    }
}
