import Foundation // swiftlint:disable:this unused_import - needed for uid_t
@testable import PengkiKit

/// A fake Mac for one test: a home folder of its own in a temp folder, and
/// fake tools that work on it.
struct FakeMac {
    let home: FakeHome
    let tools: FakeTools

    init(home: FakeHome = FakeHome()) {
        self.home = home
        self.tools = FakeTools(home: home)
    }

    /// An engine for the fake home, or for `projects` in place of its
    /// Workspace.
    func engine(
        skipped: Set<Item> = [],
        includeExtras: Bool = true,
        listsKeptFolders: Bool = false,
        projects: [String]? = nil,
    ) throws -> Engine {
        var config = ScanConfig.fromEnvironment(self.home.environment, skipped: skipped, includeExtras: includeExtras)
        config.environment = self.home.environment
        config.listsKeptFolders = listsKeptFolders
        if let projects {
            config.projectDirectories = projects
        }
        return try Engine(config: config, tools: self.tools.tools, measurer: SizeMeasurer(progressInterval: 2))
    }

    /// Runs the command line session as the original script, devclean,
    /// against the fake home: the Swift equivalent of the bats suite's
    /// `run "$DEVCLEAN" ...`. `files` stands in for the disk when given.
    func devclean(
        _ arguments: String...,
        environment overrides: [String: String?] = [:],
        input: [String]? = nil,
        files: (any FileSystemAccess)? = nil,
        effectiveUserID: uid_t = geteuid(),
    ) async -> SessionResult {
        var environment = self.home.environment
        for (key, value) in overrides {
            environment[key] = value
        }
        let terminal = BufferTerminal(input: input)
        switch CommandLineOptions.check(arguments, command: .original) {
        case .help:
            terminal.write(CommandLineOptions.usage(.original))
            return SessionResult(status: 0, terminal: terminal)
        case .version:
            terminal.write(CommandLineOptions.versionText)
            return SessionResult(status: 0, terminal: terminal)
        case let .failure(message):
            terminal.warn(message)
            return SessionResult(status: 1, terminal: terminal)
        case let .options(options):
            let status = await CommandLineSession.run(
                options,
                environment: environment,
                dependencies: Dependencies(tools: self.tools.tools, files: files ?? LiveFileSystem()),
                terminal: terminal,
                command: .original,
                effectiveUserID: effectiveUserID,
            )
            return SessionResult(status: status, terminal: terminal)
        }
    }
}
