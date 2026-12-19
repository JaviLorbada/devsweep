import Darwin
import Synchronization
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
    func `as pengki, one walk gives each name the folders its own walk would, in the same order`() async throws {
        let home = FakeHome()
        let (roots, homeReal) = try self.awkwardTree(in: home)
        defer { self.unlock(home) }
        let search = ProjectSearch(roots: roots, homeReal: homeReal)

        var found: [String: [String]] = [:]
        for name in ProjectSearch.searchedNames.union([ProjectSearch.gitName]).sorted() {
            found[name] = await search.folders(named: name).collected()
            let alone = await self.ownWalk(name, in: search)
            #expect(found[name] == alone, "\(name)")
            #expect(!alone.isEmpty, "\(name)")
        }
        #expect(found["build"]?.contains("\(homeReal)/Workspace/Gone/build") == true)
        #expect(found["Pods"]?.contains("\(FileSystem.dirname(homeReal))/Code/Game/Pods") == true)
        // A .git of every kind, but none inside a build folder.
        #expect(found[ProjectSearch.gitName]?.sortedBytewise() == ["Alias", "Linked", "Repo"].map {
            "\(homeReal)/Workspace/\($0)/.git"
        })
    }

    @Test
    func `as devclean, each name has a walk of its own, which goes inside the other build folders`() async throws {
        let home = FakeHome()
        let (roots, homeReal) = try self.awkwardTree(in: home)
        defer { self.unlock(home) }
        let search = ProjectSearch(roots: roots, homeReal: homeReal, outermostBuildFolders: false)

        let builds = await search.folders(named: "build").collected()

        #expect(builds.contains("\(homeReal)/Workspace/Mixed/target/build"))
        #expect(builds.contains("\(homeReal)/Workspace/Pkg/.build/checkouts/Dep/build"))
        let alone = await self.ownWalk("build", in: search)
        #expect(builds == alone)
    }

    @Test
    func `a caller that stops listening leaves the others every folder`() async throws {
        let home = FakeHome()
        let (roots, homeReal) = try self.awkwardTree(in: home)
        defer { self.unlock(home) }
        self.slowDown(in: home)
        let search = ProjectSearch(roots: roots, homeReal: homeReal)

        let builds = await search.folders(named: "build")
        let packages = await search.folders(named: "node_modules")
        await builds.stopListening()
        let found = await packages.collected()

        let fresh = ProjectSearch(roots: roots, homeReal: homeReal)
        let uninterrupted = await fresh.folders(named: "node_modules").collected()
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
        let late = await search.folders(named: "target").collected()

        let fresh = ProjectSearch(roots: roots, homeReal: homeReal)
        let uninterrupted = await fresh.folders(named: "target").collected()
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
            "Rust/target/dep/.git",
            "Locked/build",
            "Gone/build",
        ] {
            home.fill("\(workspace)/\(folder)")
        }
        home.symlink("\(workspace)/App", at: "\(workspace)/Link")
        home.symlink(home.outside("elsewhere"), at: "\(workspace)/Alias/node_modules")
        home.symlink("\(workspace)/Repo/.git", at: "\(workspace)/Alias/.git")
        home.write("\(workspace)/Linked/.git", "gitdir: ../Repo/.git/worktrees/Linked\n")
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

    /// The folders a walk for `name` alone finds, in its order.
    private func ownWalk(_ name: String, in search: ProjectSearch) async -> [String] {
        let found = Mutex<[String]>([])
        await search.walk(names: [name]) { _, folder in
            found.withLock { $0.append(folder) }
        }
        return found.withLock { $0 }
    }
}
