import Testing
@testable import PengkiKit

@Suite("Folders a walk found")
struct FoundFoldersTests {
    @Test
    func `a caller that stops listening leaves the walk going for the others`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        let builds = try #require(found.folders(named: "build", cancelling: walk))
        let pods = try #require(found.folders(named: "Pods", cancelling: walk))

        await builds.stopListening()
        found.append("/p/Pods", named: "Pods")
        found.append("/p/build", named: "build")
        found.finish()

        #expect(!walk.isCancelled)
        #expect(await pods.collected() == ["/p/Pods"])
    }

    @Test
    func `the walk stops once every caller has stopped listening, and no one can join it then`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        let builds = try #require(found.folders(named: "build", cancelling: walk))
        let pods = try #require(found.folders(named: "Pods", cancelling: walk))

        await builds.stopListening()
        await pods.stopListening()

        #expect(walk.isCancelled)
        #expect(found.folders(named: "target", cancelling: walk) == nil)
    }

    @Test
    func `once the walk has finished, a caller stopping changes nothing`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        found.append("/p/build", named: "build")
        found.finish()
        let builds = try #require(found.folders(named: "build", cancelling: walk))

        await builds.stopListening()

        #expect(!walk.isCancelled)
        #expect(await found.folders(named: "build", cancelling: walk)?.collected() == ["/p/build"])
    }

    /// Stands in for a walk that goes on until it's cancelled.
    private func walkUntilCancelled() -> Task<Void, Never> {
        Task {
            _ = try? await Task.sleep(for: .seconds(3600))
        }
    }
}
