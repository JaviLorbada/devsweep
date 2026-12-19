import Testing
@testable import PengkiKit

@Suite("Folders a walk found")
struct FoundFoldersTests {
    @Test
    func `a caller that stops listening leaves the walk going for the others`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        let first = try #require(found.folders(cancelling: walk))
        let second = try #require(found.folders(cancelling: walk))

        await first.stopListening()
        found.append("/p/build")
        found.finish()

        #expect(!walk.isCancelled)
        #expect(await second.collected() == ["/p/build"])
    }

    @Test
    func `the walk stops once every caller has stopped listening, and no one can join it then`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        let first = try #require(found.folders(cancelling: walk))
        let second = try #require(found.folders(cancelling: walk))

        await first.stopListening()
        await second.stopListening()

        #expect(walk.isCancelled)
        #expect(found.folders(cancelling: walk) == nil)
    }

    @Test
    func `once the walk has finished, a caller stopping changes nothing`() async throws {
        let found = FoundFolders()
        let walk = self.walkUntilCancelled()
        defer { walk.cancel() }
        found.append("/p/build")
        found.finish()
        let caller = try #require(found.folders(cancelling: walk))

        await caller.stopListening()

        #expect(!walk.isCancelled)
        #expect(await found.folders(cancelling: walk)?.collected() == ["/p/build"])
    }

    /// Stands in for a walk that goes on until it's cancelled.
    private func walkUntilCancelled() -> Task<Void, Never> {
        Task {
            _ = try? await Task.sleep(for: .seconds(3600))
        }
    }
}
