import Testing
@testable import PengkiKit

/// Which repositories git is asked for their worktrees: the walk of the
/// project folders, not git, decides, so the repositories are bare `.git`
/// folders and the worktrees the files git would write.
@Suite("Repositories asked for their worktrees")
struct WorktreeRepositoryTests {
    @Test
    func `each repository in the project folders is asked once, and none inside another`() async throws {
        let mac = FakeMac()
        self.awkwardTree(in: mac.home)
        let engine = try mac.engine(projects: self.roots(in: mac.home))

        _ = await engine.extras()

        let asked = self.asked(in: mac)
        #expect(asked.sorted() == self.expected.sorted())
        // Root by root: the second root's only repository is inside one of the first's.
        #expect(asked.last == "Workspace/Mono/packages/Kit")
    }

    @Test(arguments: [ScanOptions.report, .interactive])
    func `a scan asks the same repositories after its searches for build folders`(options: ScanOptions) async throws {
        let mac = FakeMac()
        self.awkwardTree(in: mac.home)
        let engine = try mac.engine(projects: self.roots(in: mac.home))

        var listed = false
        for await event in engine.scan(options) {
            if case .extras = event {
                listed = true
            }
        }

        #expect(listed)
        #expect(self.asked(in: mac).sorted() == self.expected.sorted())
    }

    /// The repositories asked, from the home folder.
    private let expected = [
        "Workspace/App",
        "Workspace/Mono",
        "Workspace/Sub/Inner",
        "Workspace/Linky/Inner",
        "Elsewhere/Repo",
        "Elsewhere/App.git",
        // Inside build folders, and one named like them.
        "Workspace/Game/build/_deps/json-src",
        "Workspace/Rust/target/git/dep",
        "Workspace/Py/.venv/src/pkg",
        "Workspace/build",
        "Workspace/Mono/packages/Kit",
    ]

    /// The project folders: the Workspace, a folder inside one of its
    /// repositories, and the home folder with its `~/Library`.
    private func roots(in home: FakeHome) -> [String] {
        [home.projects, "\(home.projects)/Mono/packages", home.home]
    }

    /// Repositories inside repositories, worktrees, and dependency and
    /// build folders.
    private func awkwardTree(in home: FakeHome) {
        let workspace = home.projects
        for repository in [
            "App", "App/Vendor/Lib", "Mono", "Mono/packages/Kit", "Sub/Inner", "Linky/Inner",
            "web/node_modules/pkg", "Pkg/.build/checkouts/Dep", "iOS/Pods/Lib", "Tool/DerivedData/Cache",
            "Game/build/_deps/json-src", "Rust/target/git/dep", "Py/.venv/src/pkg", "build",
            "Linked/Inner", "Away/Inner",
        ] {
            home.mkdir("\(workspace)/\(repository)/.git")
        }
        home.mkdir(home.path("Library/Developer/Repo/.git"))
        // A submodule's .git file and a symlinked .git make no repository.
        home.write("\(workspace)/Sub/.git", "gitdir: ../Super/.git/modules/sub\n")
        home.symlink("\(workspace)/App/.git", at: "\(workspace)/Linky/.git")
        // Linked worktrees: of a repository elsewhere in the home folder, of a
        // bare one, and of one outside the home folder, which isn't asked.
        self.worktree("\(workspace)/Linked", of: home.path("Elsewhere/Repo/.git"), in: home)
        self.worktree("\(workspace)/BareWork", of: home.path("Elsewhere/App.git"), in: home)
        self.worktree("\(workspace)/Away", of: home.outside("Outside/Repo/.git"), in: home)
    }

    /// A linked worktree's `.git` file, and the folder it names in the
    /// repository's git folder.
    private func worktree(_ folder: String, of gitFolder: String, in home: FakeHome) {
        let name = FileSystem.basename(folder)
        home.write("\(gitFolder)/worktrees/\(name)/commondir", "../..\n")
        home.write("\(folder)/.git", "gitdir: \(gitFolder)/worktrees/\(name)\n")
    }

    /// The folders git was asked to list the worktrees of, in order, from
    /// the real home folder.
    private func asked(in mac: FakeMac) -> [String] {
        let prefix = "git -C "
        let suffix = " worktree list --porcelain"
        let homeReal = FileSystem.physicalDirectory(mac.home.home) ?? mac.home.home
        let calls = mac.tools.log.calls
        return calls
            .filter { $0.hasPrefix(prefix) && $0.hasSuffix(suffix) }
            .map { String($0.dropFirst(prefix.count).dropLast(suffix.count)) }
            .map { $0.removingPrefix("\(homeReal)/") }
    }
}
