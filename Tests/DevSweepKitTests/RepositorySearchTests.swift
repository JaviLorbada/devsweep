import Foundation
import Testing
@testable import DevSweepKit

/// A build folder that holds a git repository is kept: the project's
/// repository ignores the folder, so it can't see the edits or commits of a
/// dependency cloned into it. Run as devclean, the folders are the script's.
@Suite("Build folders holding a git repository")
struct RepositorySearchTests {
    /// Each item, its folder, and the file that has to sit next to it.
    static let kinds: [(item: Item, folder: String, file: String)] = [
        (.swiftpmBuilds, ".build", "Package.swift"),
        (.gradleBuilds, "build", "build.gradle"),
        (.cocoapodsPods, "Pods", "Podfile.lock"),
        (.cargoBuilds, "target", "Cargo.toml"),
        (.nodeModules, "node_modules", "package.json"),
    ]

    @Test(arguments: kinds)
    func `a .git of any kind, at any depth, keeps the folder with a warning`(
        _ kind: (item: Item, folder: String, file: String),
    ) async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        // The projects' repository tracks nothing in their build folders.
        home.mkdir("\(p)/.git")
        tools.gitAnswer = { _, _ in "" }
        for project in ["Clean", "Cloned", "Linked", "Worktree"] {
            home.touch("\(p)/\(project)/\(kind.file)")
            home.fill("\(p)/\(project)/\(kind.folder)")
        }
        home.fill("\(p)/Cloned/\(kind.folder)/lib/dependency/.git")
        home.symlink(home.outside("missing"), at: "\(p)/Linked/\(kind.folder)/.git")
        home.write("\(p)/Worktree/\(kind.folder)/dependency/.git", "gitdir: /elsewhere\n")

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let result = try #require(events.result(kind.item))
        let projects = "\(engine.policy.homeReal)/Workspace"
        let clean = "\(projects)/Clean/\(kind.folder)"
        #expect(result.paths == [clean])
        let folders = try #require(result.folderKilobytes)
        #expect(folders.keys.sorted() == [clean])
        #expect(result.kilobytes == folders[clean])
        let cloned = "\(projects)/Cloned/\(kind.folder)"
        let linked = "\(projects)/Linked/\(kind.folder)"
        let worktree = "\(projects)/Worktree/\(kind.folder)"
        func kept(_ folder: String, _ repository: String) -> KeptFolder {
            KeptFolder(path: folder, repository: repository, kilobytes: SizeMeasurer().measure(folder).kilobytes)
        }
        #expect(result.kept == [
            kept(cloned, "\(cloned)/lib/dependency"),
            kept(linked, linked),
            kept(worktree, "\(worktree)/dependency"),
        ])
        #expect(result.kept?.allSatisfy { $0.kilobytes > 0 } == true)
        #expect(result.kept?.map(\.repositoryInside) == ["lib/dependency", nil, "dependency"])
        #expect(events.warnings == [
            "Skipped \(projects)/Cloned/\(kind.folder): it holds a git repository, lib/dependency.",
            "Skipped \(projects)/Linked/\(kind.folder): it is a git repository.",
            "Skipped \(projects)/Worktree/\(kind.folder): it holds a git repository, dependency.",
        ])
    }

    @Test
    func `an Xcode build folder holding a .git is kept too`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        home.touch("\(p)/App/Package.swift")
        home.fillXcodeBuild("\(p)/App/build")
        home.mkdir("\(p)/App/build/Tool/.git")

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let build = "\(engine.policy.homeReal)/Workspace/App/build"
        #expect(events.result(.xcodeBuilds)?.paths == [])
        let kilobytes = SizeMeasurer().measure(build).kilobytes
        #expect(events.result(.xcodeBuilds)?.kept == [
            KeptFolder(path: build, repository: "\(build)/Tool", kilobytes: kilobytes),
        ])
        #expect(events.warnings == [
            "Skipped \(build): it holds a git repository, Tool.",
        ])
    }

    @Test
    func `SwiftPM's own clones don't keep a folder, and a clone anywhere else does`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        for project in ["Resolved", "Edited"] {
            home.touch("\(p)/\(project)/Package.swift")
            home.fill("\(p)/\(project)/.build/checkouts/swift-nio/.git")
            home.write("\(p)/\(project)/.build/checkouts/swift-nio/Vendor/zlib/.git", "gitdir: ../../.git/modules\n")
            home.touch("\(p)/\(project)/.build/repositories/swift-nio-1a2b3c/HEAD")
            // SourceKit-LSP's background index is another SwiftPM build, with its own clones.
            home.fill("\(p)/\(project)/.build/index-build/checkouts/swift-nio/.git")
            home.touch("\(p)/\(project)/.build/index-build/repositories/swift-nio-1a2b3c/HEAD")
        }
        home.fill("\(p)/Edited/.build/debug/checkouts/Clone/.git")
        home.mkdir("\(p)/Xcode/App.xcodeproj")
        home.fillXcodeBuild("\(p)/Xcode/build")
        home.fill("\(p)/Xcode/build/SourcePackages/checkouts/swift-nio/.git")
        home.touch("\(p)/Xcode/build/SourcePackages/repositories/swift-nio-1a2b3c/HEAD")

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let projects = "\(engine.policy.homeReal)/Workspace"
        #expect(events.result(.swiftpmBuilds)?.paths == ["\(projects)/Resolved/.build"])
        #expect(events.result(.xcodeBuilds)?.paths == ["\(projects)/Xcode/build"])
        #expect(events.warnings == [
            "Skipped \(projects)/Edited/.build: it holds a git repository, debug/checkouts/Clone.",
        ])
    }

    @Test
    func `Xcode's clones in a .build it builds into don't keep the folder, and a worktree does`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        // `xcodebuild -derivedDataPath .build`, next to a Package.swift.
        for project in ["Derived", "Worktree"] {
            home.touch("\(p)/\(project)/Package.swift")
            home.fill("\(p)/\(project)/.build/DerivedData")
            home.fill("\(p)/\(project)/.build/SourcePackages/checkouts/SignIn/.git")
            home.touch("\(p)/\(project)/.build/SourcePackages/repositories/SignIn-1a2b3c/HEAD")
        }
        home.write("\(p)/Worktree/.build/worktrees/before/.git", "gitdir: /elsewhere\n")

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let projects = "\(engine.policy.homeReal)/Workspace"
        #expect(events.result(.swiftpmBuilds)?.paths == ["\(projects)/Derived/.build"])
        #expect(events.warnings == [
            "Skipped \(projects)/Worktree/.build: it holds a git repository, worktrees/before.",
        ])
    }

    @Test
    func `package clones keep no folder, wherever the build put them`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        home.touch("\(p)/Package/Package.swift")
        home.mkdir("\(p)/Xcode/App.xcodeproj")
        home.fillXcodeBuild("\(p)/Xcode/build")
        // A build script's DerivedData, one per branch, and a scratch path of its own.
        let clones = [
            "Package/.build/DerivedData/main/App-dqhkzvxnbaeolfrw/SourcePackages",
            "Package/.build/Scripts",
            "Xcode/build/DerivedData/main/App-dqhkzvxnbaeolfrw/SourcePackages",
        ]
        for folder in clones {
            home.fill("\(p)/\(folder)/checkouts/SignIn/.git")
            home.write("\(p)/\(folder)/checkouts/SignIn/Vendor/zlib/.git", "gitdir: ../../.git/modules\n")
            home.touch("\(p)/\(folder)/repositories/SignIn-1a2b3c/HEAD")
        }

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let projects = "\(engine.policy.homeReal)/Workspace"
        #expect(events.result(.swiftpmBuilds)?.paths == ["\(projects)/Package/.build"])
        #expect(events.result(.xcodeBuilds)?.paths == ["\(projects)/Xcode/build"])
        #expect(events.warnings.isEmpty)
    }

    @Test
    func `devsweep --run deletes the clean folder and keeps the one holding a clone`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        for project in ["Clean", "Cloned"] {
            home.touch("\(p)/\(project)/package.json")
            home.fill("\(p)/\(project)/node_modules")
        }
        home.fill("\(p)/Cloned/node_modules/dependency/.git")

        let terminal = BufferTerminal()
        let status = await CommandLineSession.run(
            CommandLineOptions(run: true, yes: true, skip: "homebrew,simulators"),
            environment: home.environment,
            tools: tools.tools,
            terminal: terminal,
            command: .product,
        )

        #expect(status == 0)
        #expect(!home.exists("\(p)/Clean/node_modules"))
        #expect(home.isFile("\(p)/Cloned/node_modules/dependency/.git/file"))
        let projects = try "\(PathPolicy(home: home.home).homeReal)/Workspace"
        #expect(terminal.standardError.contains(
            "Skipped \(projects)/Cloned/node_modules: it holds a git repository, dependency.\n",
        ))
    }

    @Test
    func `devclean lists them, as the script does`() async {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        home.touch("\(p)/App/Package.swift")
        home.fill("\(p)/App/.build")
        home.fill("\(p)/App/.build/lib/dependency/.git")

        let run = await devclean(home: home, tools: tools)
        #expect(run.status == 0)
        #expect(run.output.contains("SwiftPM .build folders (1)"))
        #expect(!run.output.contains("git repository"))
    }

    @Test
    func `measuring names the repository, and counts the whole folder outside the progress`() {
        let home = FakeHome()
        let folder = home.fill(home.path("Workspace/App/node_modules"))
        home.writeZeros("\(folder)/big", kilobytes: 64)
        home.fill("\(folder)/dependency/.git")

        var progress: [Int64] = []
        let measured = SizeMeasurer().measure(folder, search: RepositorySearch()) { progress.append($0) }
        let whole = SizeMeasurer().measure(folder)
        #expect(measured.repository == "\(folder)/dependency")
        #expect(measured.kilobytes == whole.kilobytes)
        #expect(measured.kilobytes >= 64)
        #expect(progress.last == 0)
        #expect(whole.repository == nil)
    }

    @Test
    func `the app lists a kept folder among the item's, flagged, without a warning`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let p = home.projects
        for project in ["Clean", "Cloned"] {
            home.touch("\(p)/\(project)/package.json")
            home.fill("\(p)/\(project)/node_modules")
        }
        home.fill("\(p)/Cloned/node_modules/dependency/.git")

        let engine = try engine(home, tools, includeExtras: false, listsKeptFolders: true)
        let events = await collect(engine)
        let result = try #require(events.result(.nodeModules))
        let projects = "\(engine.policy.homeReal)/Workspace"
        let cloned = "\(projects)/Cloned/node_modules"
        let size = SizeMeasurer().measure(cloned).kilobytes
        #expect(result.paths == ["\(projects)/Clean/node_modules", cloned])
        #expect(result.kept == [KeptFolder(path: cloned, repository: "\(cloned)/dependency", kilobytes: size)])
        #expect(result.folderKilobytes?[cloned] == size)
        #expect(result.kilobytes == result.folderKilobytes?.values.reduce(0, +))
        #expect(events.warnings.isEmpty)
    }
}
