import Foundation
import System
import Testing
@testable import PengkiKit

@Suite("Cleaning")
struct CleanTests {
    private func scanned(_ item: Item, _ engine: Engine) async throws -> ItemResult {
        try #require(await engine.scan().collected().result(item))
    }

    @Test
    func `trash mode moves each folder to the Trash and Put back restores it`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/CocoaPods"))
        home.fill(home.path("Library/Caches/Sourcery"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.count == 2)
        #expect(outcome.canPutBack)
        #expect(outcome.warnings.isEmpty)
        #expect(!home.exists(home.path("Library/Caches/CocoaPods")))
        for removed in outcome.removed {
            #expect(try home.exists(#require(removed.trashed)))
        }

        let putBack = await engine.putBack(outcome)
        #expect(putBack.failed.isEmpty)
        #expect(putBack.restored.count == 2)
        #expect(home.isFile(home.path("Library/Caches/CocoaPods/file")))
        #expect(home.isFile(home.path("Library/Caches/Sourcery/file")))
    }

    @Test
    func `Playwright MCP's browser profiles stay, and only the browsers go`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/ms-playwright/chromium-1243"))
        home.fill(home.path("Library/Caches/ms-playwright/ffmpeg-1011"))
        home.fill(home.path("Library/Caches/ms-playwright/mcp-chrome-profile"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)
        let names = result.paths.map { URL(fileURLWithPath: $0).lastPathComponent }
        #expect(names.sorted() == ["chromium-1243", "ffmpeg-1011"])

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.count == 2)
        #expect(home.isFile(home.path("Library/Caches/ms-playwright/mcp-chrome-profile/file")))
        #expect(!home.exists(home.path("Library/Caches/ms-playwright/chromium-1243")))
    }

    @Test
    func `without a Playwright MCP profile the whole Playwright folder goes, as the script's does`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/ms-playwright/chromium-1243"))
        let engine = try mac.engine()
        let result = try await scanned(.toolCaches, engine)
        #expect(result.paths.map { URL(fileURLWithPath: $0).lastPathComponent } == ["ms-playwright"])
    }

    @Test
    func `put back never replaces something that took the folder's place`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path(".npm/_cacache"))
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.npmCache, engine), mode: .trash)
        home.write(home.path(".npm/_cacache/new"), "new\n")

        let putBack = await engine.putBack(outcome)
        #expect(putBack.restored.isEmpty)
        #expect(putBack.failed == outcome.removed.map(\.original))
        #expect(home.isFile(home.path(".npm/_cacache/new")))
        #expect(!home.exists(home.path(".npm/_cacache/file")))
    }

    @Test
    func `put back refuses when the parent now leads outside home`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/CocoaPods"))
        let engine = try mac.engine()
        let outcome = try await engine.clean(self.scanned(.toolCaches, engine), mode: .trash)
        try FileManager.default.moveItem(atPath: home.path("Library/Caches"), toPath: home.outside("moved"))
        home.symlink(home.outside("moved"), at: home.path("Library/Caches"))

        let putBack = await engine.putBack(outcome)
        #expect(putBack.restored.isEmpty)
        #expect(!home.exists(home.outside("moved/CocoaPods")))
    }

    @Test
    func `trash mode rechecks each path like delete mode`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let engine = try mac.engine()
        let result = try await scanned(.swiftpmCache, engine)
        try FileManager.default.moveItem(atPath: home.path("Library/Caches"), toPath: home.outside("moved"))
        home.symlink(home.outside("moved"), at: home.path("Library/Caches"))

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == result.paths)
        #expect(outcome.warnings.first?.contains("changed since the scan") == true)
        #expect(home.isFile(home.outside("moved/org.swift.swiftpm/file")))
        #expect(!mac.tools.log.calls.contains { $0.hasPrefix("trash") })
    }

    @Test
    func `simulators and Homebrew go through their tools in either mode, and failures warn`() async throws {
        let mac = FakeMac()
        mac.tools.simctl.deleteSucceeds = false
        mac.tools.brew.cleanupSucceeds = false
        let engine = try mac.engine()
        let simulators = ItemResult(item: .simulators, paths: [], kilobytes: 4, location: "")
        let homebrew = ItemResult(item: .homebrew, paths: [], kilobytes: 4, location: "")

        let first = await engine.clean(simulators, mode: .trash)
        #expect(first.toolSucceeded == false)
        #expect(first.warnings == ["Couldn't delete unavailable simulators."])
        #expect(!first.canPutBack)
        let second = await engine.clean(homebrew, mode: .delete)
        #expect(second.warnings == ["brew cleanup failed. Run it yourself to see why."])
        #expect(mac.tools.log.contains("xcrun simctl delete unavailable"))
        #expect(mac.tools.log.contains("brew cleanup --prune=all"))
    }

    @Test
    func `paths already gone are skipped quietly`() async throws {
        let mac = FakeMac()
        let engine = try mac.engine()
        let result = ItemResult(
            item: .npmCache,
            paths: [engine.policy.homeReal + "/.npm/_cacache"],
            kilobytes: 4,
            location: "",
        )
        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.isEmpty && outcome.skipped.isEmpty && outcome.warnings.isEmpty)
    }
}

@Suite("Command line session")
struct SessionTests {
    @Test
    func `the prompt deletes only on y, Y, yes or YES`() async {
        for (answer, deletes) in [
            ("y", true),
            ("YES", true),
            ("  yes  ", true),
            ("Yes", false),
            ("n", false),
            ("", false),
        ] {
            let mac = FakeMac()
            let home = mac.home
            home.fill(home.path("Library/Caches/org.swift.swiftpm"))
            let run = await mac.devclean("--run", input: [answer])
            #expect(run.status == 0)
            #expect(run.standardOutput.contains("Delete 4 KB? [y/N] "))
            #expect(home.exists(home.path("Library/Caches/org.swift.swiftpm")) != deletes, "answer \(answer)")
            #expect(run.output.contains("Nothing deleted.") != deletes)
        }
    }

    @Test
    func `closing input at the prompt deletes nothing`() async {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let run = await mac.devclean("--run", input: [])
        #expect(run.status == 0)
        #expect(run.standardOutput.hasSuffix("Delete 4 KB? [y/N] Nothing deleted.\n"))
        #expect(home.exists(home.path("Library/Caches/org.swift.swiftpm")))
    }

    @Test
    func `--run with nothing found says so without asking`() async {
        let mac = FakeMac()
        let run = await mac.devclean("--run", input: nil)
        #expect(run.status == 0)
        #expect(run.standardOutput.hasSuffix("\nNothing to clean.\n"))
        #expect(!run.output.contains("Also worth a look"))
    }

    @Test
    func `simulator running blocks --run too, unless the Xcode items are skipped`() async {
        let mac = FakeMac()
        let home = mac.home
        mac.tools.running = [.simulator]
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        let blocked = await mac.devclean("--run", "--yes")
        #expect(blocked.status == 1)
        #expect(blocked.standardError == "devclean: Quit Simulator first, then run devclean --run again.\n")

        let allowed = await mac.devclean(
            "--run",
            "--yes",
            "--skip",
            "derived-data,simulators,device-installs,device-support",
        )
        #expect(allowed.status == 0)
        #expect(!home.exists(home.path("Library/Caches/org.swift.swiftpm")))
    }

    @Test
    func `report mode never asks about running apps`() async {
        let mac = FakeMac()
        mac.tools.running = [.xcode]
        let run = await mac.devclean()
        #expect(run.status == 0)
        #expect(!mac.tools.log.calls.contains { $0.hasPrefix("pgrep") })
    }

    @Test
    func `refuses to run as root or without a usable HOME`() async {
        let mac = FakeMac()
        let home = mac.home
        let root = await mac.devclean(effectiveUserID: 0)
        #expect(root.status == 1)
        #expect(root
            .standardError == "devclean: Don't run devclean with sudo. Everything it cleans belongs to your user.\n")
        let noHome = await mac.devclean(environment: ["HOME": home.path("missing")])
        #expect(noHome.status == 1)
        #expect(noHome.standardError == "devclean: HOME must be your home folder.\n")
        #expect(noHome.standardOutput.isEmpty)
    }

    @Test
    func `dim text only on a terminal, and never with NO_COLOR`() async {
        let mac = FakeMac()
        let home = mac.home
        let terminal = BufferTerminal(outputIsInteractive: true)
        _ = await CommandLineSession.run(
            CommandLineOptions(),
            environment: home.environment,
            tools: mac.tools.tools,
            terminal: terminal,
        )
        #expect(terminal.standardOutput.contains("\u{1B}[2m~/Library/Developer/Xcode/DerivedData\u{1B}[0m"))

        let plain = BufferTerminal(outputIsInteractive: true)
        var environment = home.environment
        environment["NO_COLOR"] = "1"
        _ = await CommandLineSession.run(
            CommandLineOptions(),
            environment: environment,
            tools: mac.tools.tools,
            terminal: plain,
        )
        #expect(!plain.standardOutput.contains("\u{1B}"))
    }

    @Test
    func `deleting prints each item, then the free space before and after`() async {
        let mac = FakeMac()
        let home = mac.home
        home.fill(home.path("Library/Caches/org.swift.swiftpm"))
        home.fill(home.path("Library/Caches/CocoaPods"))
        let run = await mac.devclean("--run", "--yes")
        #expect(run.standardOutput.containsInOrder(
            "  Deleting SwiftPM package cache...\n", "  Deleting Tool caches (1)...\n", "\nDone. Free space: ", " -> ",
        ))
        #expect(!run.output.contains("Deleting Homebrew"))
    }

    @Test
    func `a folder that can't be deleted is left alone with its errno, and the warning says why`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let locked = home.fill(home.path("Library/Caches/CocoaPods/locked"))
        unsafe chmod(locked, 0o555)
        defer { unsafe chmod(locked, 0o755) }
        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.toolCaches))

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.failed == result.paths)
        #expect(outcome.reasons == Dictionary(uniqueKeysWithValues: result.paths.map { ($0, .permissionDenied) }))
        #expect(outcome.warnings == result.paths.map {
            "Couldn't fully delete \(engine.policy.tilde($0)): some of it is read-only or belongs to another user"
        })
    }
}
