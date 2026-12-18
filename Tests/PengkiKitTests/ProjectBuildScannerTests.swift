import Foundation
import Synchronization
import Testing
@testable import PengkiKit

/// Other languages' build folders, as pengki finds them: each next to its
/// project's file, only the outermost, never one git tracks. Run as devclean,
/// the tool doesn't know them, as the bash script doesn't.
@Suite("Other languages' build folders")
struct ProjectBuildScannerTests {
    /// Each item, its folder, and the file that has to sit next to it.
    static let kinds: [(item: Item, folder: String, file: String)] = [
        (.cocoapodsPods, "Pods", "Podfile.lock"),
        (.cargoBuilds, "target", "Cargo.toml"),
        (.nodeModules, "node_modules", "package.json"),
    ]

    @Test(arguments: kinds)
    func `a folder is found next to its project's file, and ignored without one`(
        _ kind: (item: Item, folder: String, file: String),
    ) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        home.touch("\(p)/App/\(kind.file)")
        home.fill("\(p)/App/\(kind.folder)")
        home.fill("\(p)/Loose/\(kind.folder)")
        home.mkdir("\(p)/Odd/\(kind.file)")
        home.fill("\(p)/Odd/\(kind.folder)")

        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(kind.item))
        #expect(result.paths == ["\(engine.policy.homeReal)/Workspace/App/\(kind.folder)"])
        #expect(result.label == "\(kind.item.name) (1)")
        #expect(result.kilobytes > 0)
    }

    @Test(arguments: kinds)
    func `a folder inside another build folder belongs to it, and isn't listed`(
        _ kind: (item: Item, folder: String, file: String),
    ) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        home.touch("\(p)/App/\(kind.file)")
        home.fill("\(p)/App/\(kind.folder)")
        home.touch("\(p)/App/\(kind.folder)/dependency/\(kind.file)")
        home.fill("\(p)/App/\(kind.folder)/dependency/\(kind.folder)")
        for outer in [".build", "build", "target", ".venv", "node_modules", "Pods"] {
            home.touch("\(p)/Tool/\(outer)/lib/dependency/\(kind.file)")
            home.fill("\(p)/Tool/\(outer)/lib/dependency/\(kind.folder)")
        }

        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(kind.item))
        #expect(result.paths == ["\(engine.policy.homeReal)/Workspace/App/\(kind.folder)"])
    }

    @Test
    func `pengki counts a build folder inside another item's once, as part of the outer one`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        // Kotlin Multiplatform: npm installs into Gradle's build folder.
        home.touch("\(p)/kmp/build.gradle.kts")
        home.fill("\(p)/kmp/build")
        home.touch("\(p)/kmp/build/js/package.json")
        home.fill("\(p)/kmp/build/js/node_modules")
        // A Rust project that builds a Swift package into its target folder.
        home.touch("\(p)/rust/Cargo.toml")
        home.fill("\(p)/rust/target")
        home.touch("\(p)/rust/target/swift/Package.swift")
        home.fill("\(p)/rust/target/swift/.build")

        let engine = try mac.engine()
        let events = await engine.scan().collected()
        let projects = "\(engine.policy.homeReal)/Workspace"
        #expect(events.result(.gradleBuilds)?.paths == ["\(projects)/kmp/build"])
        #expect(events.result(.nodeModules)?.paths == [])
        #expect(events.result(.cargoBuilds)?.paths == ["\(projects)/rust/target"])
        #expect(events.result(.swiftpmBuilds)?.paths == [])
    }

    @Test(arguments: kinds)
    func `a folder git tracks is left alone`(_ kind: (item: Item, folder: String, file: String)) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        home.touch("\(p)/Tracked/\(kind.file)")
        home.fill("\(p)/Tracked/\(kind.folder)")
        home.git(["-C", "\(p)/Tracked", "init", "-q"])
        home.git(["-C", "\(p)/Tracked", "add", "-f", "\(kind.folder)/file"])
        home.touch("\(p)/Ignored/\(kind.file)")
        home.fill("\(p)/Ignored/\(kind.folder)")
        home.git(["-C", "\(p)/Ignored", "init", "-q"])

        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(kind.item))
        #expect(result.paths == ["\(engine.policy.homeReal)/Workspace/Ignored/\(kind.folder)"])
    }

    @Test(arguments: [ScanOptions.report, .interactive])
    func `a folder's size counts as soon as the search finds it`(_ options: ScanOptions) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        // Each in a git repository, so git is asked about each folder.
        for project in ["A", "B"] {
            home.mkdir("\(p)/\(project)/.git")
            home.touch("\(p)/\(project)/package.json")
            home.writeZeros("\(p)/\(project)/node_modules/blob", kilobytes: 64)
        }
        // Git answers for the second folder once a size has come in, or
        // after ten seconds.
        let asked = Mutex(0)
        let counted = Mutex(false)
        let answeredSecond = Mutex(false)
        mac.tools.gitAnswer = { _, _ in
            if asked.withLock({ $0 += 1; return $0 }) == 2 {
                let deadline = ContinuousClock.now + .seconds(10)
                while !counted.withLock({ $0 }), ContinuousClock.now < deadline {
                    try? await Task.sleep(for: .milliseconds(10))
                }
                answeredSecond.withLock { $0 = true }
            }
            return ""
        }

        let engine = try mac.engine(skipped: Set(Item.allCases).subtracting([.nodeModules]), includeExtras: false)
        var countedBeforeSecondAnswer: Bool?
        var result: ItemResult?
        for await event in engine.scan(options) {
            switch event {
            case let .progress(.nodeModules, bytes) where bytes > 0 && countedBeforeSecondAnswer == nil:
                countedBeforeSecondAnswer = !answeredSecond.withLock { $0 }
                counted.withLock { $0 = true }
            case let .finished(finished):
                result = finished
            default:
                break
            }
        }
        #expect(countedBeforeSecondAnswer == true)
        #expect(result?.paths == ["A", "B"].map { "\(engine.policy.homeReal)/Workspace/\($0)/node_modules" })
        #expect(result?.kilobytes == 128)
    }

    @Test(arguments: [ScanOptions.report, .interactive])
    func `a search that finds nothing to list still ends`(_ options: ScanOptions) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        home.touch("\(p)/App/package.json")
        home.fill("\(p)/Loose/node_modules")

        let engine = try mac.engine(skipped: Set(Item.allCases).subtracting([.nodeModules]), includeExtras: false)
        var events: [ScanEvent] = []
        for await event in engine.scan(options) {
            events.append(event)
        }
        let result = try #require(events.result(.nodeModules))
        #expect(result.paths.isEmpty)
        #expect(result.kilobytes == 0)
        #expect(!events.contains {
            if case let .progress(_, bytes) = $0 {
                bytes > 0
            } else {
                false
            }
        })
        #expect(events.contains {
            if case .done = $0 {
                true
            } else {
                false
            }
        })
    }

    @Test(arguments: kinds)
    func `a symlinked folder is never followed`(_ kind: (item: Item, folder: String, file: String)) async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        home.fill(home.outside("outside"))
        home.touch("\(p)/Linked/\(kind.file)")
        home.symlink(home.outside("outside"), at: "\(p)/Linked/\(kind.folder)")

        let result = try #require(await mac.engine().scan().collected().result(kind.item))
        #expect(result.paths.isEmpty)
        #expect(home.isFile(home.outside("outside/file")))
    }

    @Test
    func `pengki's report lists them, and its help names them`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        for kind in Self.kinds {
            home.touch("\(p)/App/\(kind.file)")
            home.fill("\(p)/App/\(kind.folder)")
        }
        let terminal = BufferTerminal()
        let status = await CommandLineSession.run(
            CommandLineOptions(),
            environment: home.environment,
            tools: mac.tools.tools,
            terminal: terminal,
            command: .product,
        )

        #expect(status == 0)
        #expect(terminal.output.containsInOrder(
            "  gradle-builds    Gradle build folders",
            "  cocoapods-pods   CocoaPods Pods folders (1)",
            "                   Pods next to a Podfile.lock, in project folders\n",
            "  cargo-builds     Cargo target folders (1)",
            "                   target next to a Cargo.toml, in project folders\n",
            "  node-modules     node_modules folders (1)",
            "                   node_modules next to a package.json, in project folders\n",
            "  npm-cache        npm cache",
        ))
        #expect(CommandLineOptions.usage().contains(
            "  gradle-builds    build folders next to a Gradle build file\n"
                + "  cocoapods-pods   Pods folders next to a Podfile.lock\n"
                + "  cargo-builds     target folders next to a Cargo.toml\n"
                + "  node-modules     node_modules folders next to a package.json\n"
                + "  npm-cache        npm's download cache\n",
        ))
        #expect(try ScanConfig.parseSkip("node-modules,cargo-builds,cocoapods-pods")
            == [.nodeModules, .cargoBuilds, .cocoapodsPods])
    }

    @Test
    func `devclean doesn't know them: its report, --skip and help stay the script's`() async {
        let mac = FakeMac()
        let home = mac.home
        let p = home.projects
        for kind in Self.kinds {
            home.touch("\(p)/App/\(kind.file)")
            home.fill("\(p)/App/\(kind.folder)")
        }
        // The script's search looks inside .venv and target folders.
        home.touch("\(p)/Tool/target/Swift/Package.swift")
        home.fill("\(p)/Tool/target/Swift/.build")
        home.touch("\(p)/Tool/.venv/Swift/Package.swift")
        home.fill("\(p)/Tool/.venv/Swift/.build")

        let run = await mac.devclean()
        #expect(run.status == 0)
        for kind in Self.kinds {
            #expect(!run.output.contains(kind.item.rawValue))
        }
        #expect(run.output.contains("SwiftPM .build folders (2)"))

        let skip = await mac.devclean("--skip", "node-modules")
        #expect(skip.status == 1)
        #expect(skip.standardError == "devclean: Unknown item 'node-modules'. Items: derived-data simulators "
            + "device-installs device-support swiftpm-cache swiftpm-builds xcode-builds gradle-builds npm-cache "
            + "homebrew tool-caches\n")
        for kind in Self.kinds {
            #expect(!CommandLineOptions.usage(.original).contains(kind.item.rawValue))
        }
    }
}
