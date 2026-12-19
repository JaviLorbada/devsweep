import Darwin
import Testing
@testable import PengkiKit

@Suite("Project folder search")
struct ProjectSearchTests {
    @Test
    func `callers for the same name share its walk, and each gets every folder in the walk's order`() async throws {
        let mac = FakeMac()
        let home = mac.home
        for project in ["A", "B", "C"] {
            home.fill("\(home.projects)/\(project)/build")
        }
        let homeReal = try mac.engine().policy.homeReal
        let search = ProjectSearch(roots: ["\(homeReal)/Workspace"], homeReal: homeReal)

        async let first = search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }
        async let second = search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }
        let together = await [first, second]
        let late = await search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }

        #expect(together[0].sortedBytewise() == ["A", "B", "C"].map { "\(homeReal)/Workspace/\($0)/build" })
        #expect(together[1] == together[0])
        #expect(late == together[0])
    }

    @Test
    func `a caller that stops listening leaves the others every folder`() async throws {
        let home = FakeHome()
        let (roots, homeReal) = try self.awkwardTree(in: home)
        defer { self.unlock(home) }
        self.slowDown(in: home)
        let search = ProjectSearch(roots: roots, homeReal: homeReal)

        let first = await search.folders(named: "build")
        let second = await search.folders(named: "build")
        await first.stopListening()
        let found = await second.collected()

        let fresh = ProjectSearch(roots: roots, homeReal: homeReal)
        let uninterrupted = await fresh.folders(named: "build").collected()
        #expect(found == uninterrupted)
    }

    @Test
    func `a caller after every caller has stopped listening still gets every folder`() async throws {
        let home = FakeHome()
        let (roots, homeReal) = try self.awkwardTree(in: home)
        defer { self.unlock(home) }
        self.slowDown(in: home)
        let search = ProjectSearch(roots: roots, homeReal: homeReal)

        let builds = await search.folders(named: "build")
        await builds.stopListening()
        let late = await search.folders(named: "build").collected()

        let fresh = ProjectSearch(roots: roots, homeReal: homeReal)
        let uninterrupted = await fresh.folders(named: "build").collected()
        #expect(late == uninterrupted)
    }

    /// Nested and awkward build folders under two roots, the first the home
    /// folder with its `~/Library`: the roots, and the real home folder.
    private func awkwardTree(in home: FakeHome) throws -> (roots: [String], homeReal: String) {
        let workspace = home.projects
        for folder in [
            "App/build/node_modules/left-pad",
            "Web/node_modules/pkg/.build/debug",
            "Web/node_modules/pkg/node_modules/dep",
            "iOS/Pods/Alamofire",
            "iOS/Pods/Target Support Files/target",
            "Py/.venv/lib/target/debug",
            "Rust/target/debug",
            "Rust/crates/core/target/release",
            "Pkg/.build/checkouts/Dep/build",
            "Pkg/.build/checkouts/Dep/.build",
            "Mixed/target/build",
            "Repo/.git/build",
            "Locked/build",
            "Gone/build",
        ] {
            home.fill("\(workspace)/\(folder)")
        }
        home.symlink("\(workspace)/App", at: "\(workspace)/Link")
        home.symlink(home.outside("elsewhere"), at: "\(workspace)/Alias/node_modules")
        home.fill(home.path("Library/Developer/Project/build"))
        home.fill(home.path("Library/node_modules/x"))
        home.fill(home.outside("Code/Game/build"))
        home.fill(home.outside("Code/Game/Pods/Firebase"))
        unsafe chmod("\(workspace)/Locked", 0)
        unsafe chmod("\(workspace)/Gone/build", 0)
        let rootReal = try #require(FileSystem.physicalDirectory(home.root))
        return (["\(rootReal)/home", "\(rootReal)/Code"], "\(rootReal)/home")
    }

    /// Enough folders that the walk is still going when a caller stops.
    private func slowDown(in home: FakeHome) {
        for index in 0..<1000 {
            home.mkdir("\(home.projects)/Sources/\(index)")
        }
    }

    private func unlock(_ home: FakeHome) {
        unsafe chmod("\(home.projects)/Locked", 0o755)
        unsafe chmod("\(home.projects)/Gone/build", 0o755)
    }
}
