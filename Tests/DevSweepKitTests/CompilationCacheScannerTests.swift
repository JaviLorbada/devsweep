import Testing
@testable import DevSweepKit

struct CompilationCacheScannerTests {
    @Test
    func `lists shared caches separately from the cache in DerivedData`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let acme = "Library/Caches/Acme/CompilationCache.noindex"
        let atlas = "Library/Caches/Atlas Tools/CompilationCache.noindex"
        home.fill(home.path(acme))
        home.fill(home.path(atlas))
        home.fill(home.path("\(FakeHome.derivedData)/CompilationCache.noindex"))
        home.fill(home.path("Library/Caches/Acme/SourcePackages"))

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let result = try #require(events.result(.compilationCache))
        let expected = [acme, atlas].map { "\(engine.policy.homeReal)/\($0)" }
        #expect(result.paths == expected)
        #expect(result.kilobytes > 0)
        #expect(result.folderKilobytes?.keys.sorted() == expected)
        #expect(result.item.family == .xcode)
        #expect(result.item.needsXcodeClosed)
        #expect((events.result(.derivedData)?.derivedData?.compilationCacheKilobytes ?? 0) > 0)

        let outcome = await engine.clean([.folder(expected[0])], of: result, mode: .trash)
        #expect(outcome.outcome.removed.map(\.original) == [expected[0]])
        #expect(home.isDirectory(home.path(atlas)))
        #expect(home.isDirectory(home.path("Library/Caches/Acme/SourcePackages")))
    }

    @Test
    func `looks one namespace deep and leaves links, files and other items' caches alone`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let root = "Library/Caches"
        let custom = home.fill(home.path("\(root)/Custom/CompilationCache.noindex"))
        tools.customDerivedData = home.path("\(root)/Custom")
        let outside = home.fill(home.outside("CompilationCache.noindex"))
        home.symlink(outside, at: home.path("\(root)/External/CompilationCache.noindex"))
        home.fill(home.path("BuildCache/CompilationCache.noindex"))
        home.symlink(home.path("BuildCache"), at: home.path("\(root)/Alias"))
        home.fill(home.path("\(root)/org.swift.swiftpm/CompilationCache.noindex"))
        home.fill(home.path("\(root)/Acme/Build/CompilationCache.noindex"))
        home.fill(home.path("\(root)/CompilationCache.noindex"))
        home.touch(home.path("\(root)/Loose/CompilationCache.noindex"))

        let keep = home.fill(home.path("\(root)/Acme/CompilationCache.noindex"))
        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let expected = try #require(engine.policy.safePath(keep))
        #expect(events.result(.compilationCache)?.paths == [expected])
        #expect((events.result(.derivedData)?.derivedData?.compilationCacheKilobytes ?? 0) > 0)
        #expect(home.isDirectory(custom))
    }

    @Test
    func `devsweep reports the cache in its own row while devclean leaves it out`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        home.fill(home.path("Library/Caches/Acme/CompilationCache.noindex"))
        let dependencies = Dependencies(tools: tools.tools)

        for command in [CommandName.product, .original] {
            let terminal = BufferTerminal()
            let status = await CommandLineSession.run(
                CommandLineOptions(),
                environment: home.environment,
                dependencies: dependencies,
                terminal: terminal,
                command: command,
            )
            let product = command == .product
            #expect(status == 0)
            #expect(terminal.output.contains("  compile-cache    Shared Xcode compilation cache (1) ") == product)
            #expect(CommandLineOptions.usage(command).contains("  compile-cache    Shared Xcode") == product)
        }
        #expect(try ScanConfig.parseSkip("compile-cache") == [.compilationCache])
        #expect(throws: PreflightError.self) {
            try ScanConfig.parseSkip("compile-cache", command: .original)
        }
    }

    @Test
    func `cleaning it waits for Xcode to quit`() async {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let path = home.fill(home.path("Library/Caches/Acme/CompilationCache.noindex"))
        tools.running = [.xcode]
        let terminal = BufferTerminal()
        let skips = Item.allCases.filter { $0 != .compilationCache }.map(\.id).joined(separator: ",")
        let status = await CommandLineSession.run(
            CommandLineOptions(run: true, yes: true, skip: skips),
            environment: home.environment,
            dependencies: Dependencies(tools: tools.tools),
            terminal: terminal,
        )
        #expect(status == 1)
        #expect(terminal.standardError.contains("Quit Xcode first"))
        #expect(home.isDirectory(path))
    }
}
