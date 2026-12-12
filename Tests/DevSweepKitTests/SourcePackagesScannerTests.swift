import Testing
@testable import DevSweepKit

struct SourcePackagesScannerTests {
    @Test
    func `counts package caches with checkouts, repositories and artifacts`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        let acme = home.path("Library/Caches/Acme/SourcePackages")
        let atlas = home.path("Library/Caches/Atlas Tools/SourcePackages")
        self.fillCache(acme, in: home)
        self.fillCache(atlas, in: home)
        home.fill(home.path("Library/Caches/Acme/CompilationCache.noindex"))
        home.fill(home.path("Library/Caches/Loose/SourcePackages"))

        let incomplete = home.path("Library/Caches/Incomplete/SourcePackages")
        home.mkdir("\(incomplete)/checkouts")
        home.mkdir("\(incomplete)/repositories")
        home.touch("\(incomplete)/artifacts")
        let linked = home.path("Library/Caches/Linked/SourcePackages")
        home.mkdir("\(linked)/checkouts")
        home.mkdir("\(linked)/repositories")
        home.symlink("\(acme)/artifacts", at: "\(linked)/artifacts")

        let engine = try engine(home, tools, includeExtras: false)
        let events = await collect(engine)
        let result = try #require(events.result(.sourcePackages))
        let acmePath = try #require(engine.policy.safePath(acme))
        let atlasPath = try #require(engine.policy.safePath(atlas))
        #expect(result.paths == [acmePath, atlasPath])
        #expect(result.kilobytes > 0)
        #expect(result.folderKilobytes?.keys.sorted() == [acmePath, atlasPath])
        #expect(result.item.family == .swiftPackages)
        #expect(Family.swiftPackages.items == [.sourcePackages, .swiftpmCache, .swiftpmBuilds])
        #expect(result.item.needsXcodeClosed)
        #expect(events.result(.compilationCache)?.paths.count == 1)

        let outcome = await engine.clean([.folder(acmePath)], of: result, mode: .trash)
        #expect(outcome.outcome.removed.map(\.original) == [acmePath])
        #expect(home.isDirectory(atlas))
        #expect(home.isDirectory(home.path("Library/Caches/Acme/CompilationCache.noindex")))
    }

    @Test
    func `keeps shared package checkouts already counted by other items`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        tools.customDerivedData = home.path("Library/Caches/Acme")
        self.fillCache(home.path("Library/Caches/Acme/SourcePackages"), in: home)
        self.fillCache(home.path("Library/Caches/org.swift.swiftpm/SourcePackages"), in: home)
        self.fillCache(home.path("Library/Caches/CocoaPods/SourcePackages"), in: home)
        self.fillCache(home.path("PackageCache/SourcePackages"), in: home)
        home.symlink(home.path("PackageCache"), at: home.path("Library/Caches/Alias"))

        let events = try await collect(engine(home, tools, includeExtras: false))
        #expect(events.result(.sourcePackages)?.paths == [])
        #expect(events.result(.derivedData)?.paths.count == 1)
        #expect(events.result(.swiftpmCache)?.paths.count == 1)
        #expect(events.result(.toolCaches)?.paths.count == 1)
    }

    @Test
    func `devsweep reports package checkouts and devclean leaves them out`() async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        self.fillCache(home.path("Library/Caches/Acme/SourcePackages"), in: home)
        for command in [CommandName.product, .original] {
            let terminal = BufferTerminal()
            let status = await CommandLineSession.run(
                CommandLineOptions(),
                environment: home.environment,
                dependencies: Dependencies(tools: tools.tools),
                terminal: terminal,
                command: command,
            )
            let product = command == .product
            #expect(status == 0)
            #expect(terminal.output.containsInOrder(
                "  swiftpm-cache    SwiftPM package cache",
                "  source-packages  Shared package checkouts (1) ",
                "  swiftpm-builds   SwiftPM .build folders",
            ) == product)
            #expect(terminal.output.contains("~/Library/Caches/*/SourcePackages\n") == product)
            #expect(CommandLineOptions.usage(command).contains(
                "  swiftpm-cache    SwiftPM's shared package clones\n"
                    + "  source-packages  Shared Xcode package checkouts in ~/Library/Caches\n"
                    + "  swiftpm-builds",
            ) == product)
        }
        let packageItems = Item.quickestFirst.drop(while: { $0 != .swiftpmCache })
        #expect(Array(packageItems.prefix(2)) == [.swiftpmCache, .sourcePackages])
        #expect(try ScanConfig.parseSkip("source-packages") == [.sourcePackages])
        #expect(throws: PreflightError.self) {
            try ScanConfig.parseSkip("source-packages", command: .original)
        }
    }

    private func fillCache(_ folder: String, in home: FakeHome) {
        home.fill("\(folder)/checkouts/Library/.git")
        home.fill("\(folder)/repositories")
        home.fill("\(folder)/artifacts")
    }
}
