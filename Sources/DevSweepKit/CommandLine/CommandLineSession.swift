import Darwin

/// Where a command line session reads and writes.
public protocol Terminal: Sendable {
    func write(_ text: String)
    /// Writes a warning line as `<command>: message`.
    func warn(_ message: String)
    func readLine() -> String?
    /// Standard input is a terminal someone can answer from.
    var inputIsInteractive: Bool { get }
    /// Standard output is a terminal, so dim text shows.
    var outputIsInteractive: Bool { get }
}

/// The bash script's `main`, from preflight to "Done.", returning its exit status.
public enum CommandLineSession {
    /// With the real disk and clock and these tools; what most tests use.
    /// With the real disk and clock and these tools, run as the original
    /// script: what the parity tests compare with its output.
    static func run(
        _ options: CommandLineOptions,
        environment: [String: String],
        tools: Tools,
        terminal: any Terminal,
        command: CommandName = .original,
        effectiveUserID: uid_t = geteuid(),
    ) async -> Int32 {
        await self.run(
            options,
            environment: environment,
            dependencies: Dependencies(tools: tools),
            terminal: terminal,
            command: command,
            effectiveUserID: effectiveUserID,
        )
    }

    public static func run(
        _ options: CommandLineOptions,
        environment: [String: String],
        dependencies: Dependencies,
        terminal: any Terminal,
        command: CommandName = .product,
        effectiveUserID: uid_t = geteuid(),
    ) async -> Int32 {
        let engine: Engine
        do throws(PreflightError) {
            // The script's preflight order: root and HOME first, then --skip.
            _ = try PathPolicy.preflight(home: environment["HOME"] ?? "", effectiveUserID: effectiveUserID)
            let skipped = try ScanConfig.parseSkip(options.skip ?? "", command: command)
            let config = ScanConfig.fromEnvironment(
                environment,
                projects: options.projects,
                skipped: skipped,
                includeExtras: !options.run,
                command: command,
            )
            engine = try Engine(config: config, dependencies: dependencies, effectiveUserID: effectiveUserID)
        } catch {
            terminal.warn(error.description(for: command))
            return 1
        }

        if options.run, !engine.config.skipsEverythingXcodeUses {
            for app in DeveloperApp.allCases where await dependencies.tools.runningApps.isRunning(app) {
                terminal.warn("Quit \(app.rawValue) first, then run \(command.name) --run again.")
                return 1
            }
        }

        let style: ReportStyle = terminal.outputIsInteractive && (environment["NO_COLOR"] ?? "").isEmpty
            ? .terminal
            : .plain
        let found = await self.report(engine, on: terminal, style: style, command: command)

        guard options.run else {
            terminal.write(Report.closing(foundAnything: !found.isEmpty, command: command))
            return 0
        }
        guard !found.isEmpty else {
            terminal.write(Report.closing(foundAnything: false, command: command))
            return 0
        }

        if !options.yes, let status = self.askToDelete(found, on: terminal) {
            return status
        }

        await self.delete(found, with: engine, on: terminal)
        return 0
    }

    /// Scans, writing each line of the report as it comes, and returns the
    /// items that take up space.
    private static func report(
        _ engine: Engine,
        on terminal: any Terminal,
        style: ReportStyle,
        command: CommandName,
    ) async -> [ItemResult] {
        terminal.write(Report.scanning)

        var found: [ItemResult] = []
        for await event in engine.scan() {
            switch event {
            case let .projectFolders(folders):
                terminal.write(Report.projectFolders(folders, command: command))
            case let .warning(message):
                terminal.warn(message)
            case let .finished(result):
                if !result.isEmpty {
                    found.append(result)
                }
                terminal.write(Report.row(result, style: style))
            case let .done(totalBytes, _):
                // Finder's figure, asked for here rather than by the scan,
                // which the app runs and has no use for it.
                await terminal.write(Report.summary(
                    totalKilobytes: found.isEmpty ? nil : totalBytes / 1024,
                    freeBytes: engine.freeBytes(),
                ))
            case let .extras(extras):
                terminal.write(Report.extras(
                    extras,
                    staleDays: engine.config.staleDays,
                    policy: engine.policy,
                    style: style,
                    command: command,
                ))
            case .started,
                 .progress,
                 .android:
                break
            }
        }
        return found
    }

    /// The question `--run` asks without `--yes`: nil on a yes, otherwise the
    /// status to exit with.
    private static func askToDelete(_ found: [ItemResult], on terminal: any Terminal) -> Int32? {
        guard terminal.inputIsInteractive else {
            terminal.warn("Not deleting without confirmation. Add --yes to confirm.")
            return 1
        }

        terminal.write(Report.confirmation(totalKilobytes: found.reduce(0) { $0 + $1.kilobytes }))
        let answer = (terminal.readLine() ?? "").trimmingIFSWhitespace()
        guard ["y", "Y", "yes", "YES"].contains(answer) else {
            terminal.write("Nothing deleted.\n")
            return 0
        }

        return nil
    }

    /// Deletes each item found, then says how much space that freed.
    private static func delete(_ found: [ItemResult], with engine: Engine, on terminal: any Terminal) async {
        let before = await engine.freeBytes()
        for result in found {
            terminal.write(Report.deleting(result))
            let outcome = await engine.clean(result, mode: .delete)
            outcome.warnings.forEach(terminal.warn)
        }
        await terminal.write(Report.done(freeBefore: before, freeAfter: engine.freeBytes()))
    }
}

extension String {
    /// What `read -r` leaves of a line: leading and trailing spaces, tabs and newlines removed.
    func trimmingIFSWhitespace() -> String {
        let isBlank: (Character) -> Bool = { $0 == " " || $0 == "\t" || $0 == "\n" }
        return String(drop(while: isBlank).reversed().drop(while: isBlank).reversed())
    }
}

/// Standard input, output and error, unbuffered, so lines from the tool and
/// from the tools it runs arrive in the order they were written.
public struct StandardTerminal: Terminal {
    /// The name warnings start with.
    public let command: CommandName

    public init(command: CommandName = .product) {
        self.command = command
    }

    public func write(_ text: String) {
        Self.write(STDOUT_FILENO, text)
    }

    public func warn(_ message: String) {
        Self.write(STDERR_FILENO, "\(self.command.name): \(message)\n")
    }

    public func readLine() -> String? {
        Swift.readLine(strippingNewline: true)
    }

    public var inputIsInteractive: Bool {
        isatty(STDIN_FILENO) != 0
    }

    public var outputIsInteractive: Bool {
        isatty(STDOUT_FILENO) != 0
    }

    private static func write(_ descriptor: Int32, _ text: String) {
        let bytes = Array(text.utf8)
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBufferPointer {
                Darwin.write(descriptor, $0.baseAddress, $0.count)
            }
            if written < 0, errno == EINTR {
                continue
            }
            if written <= 0 {
                return
            }
            offset += written
        }
    }
}
