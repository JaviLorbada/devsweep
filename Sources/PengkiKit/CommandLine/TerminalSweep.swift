/// What a command line session does once its preflight passes: report, ask
/// and delete, with the engine it scans with, on the terminal it writes to.
struct TerminalSweep {
    let engine: Engine
    let terminal: any Terminal
    let style: ReportStyle
    let command: CommandName

    /// Scans, writing each line of the report as it comes, and returns the
    /// items that take up space.
    func report() async -> [ItemResult] {
        self.terminal.write(Report.scanning)

        var found: [ItemResult] = []
        for await event in self.engine.scan() {
            switch event {
            case let .projectFolders(folders):
                self.terminal.write(Report.projectFolders(folders, command: self.command))
            case let .warning(message):
                self.terminal.warn(message)
            case let .finished(result):
                if !result.isEmpty {
                    found.append(result)
                }
                self.terminal.write(Report.row(result, style: self.style, command: self.command))
            case let .done(totalBytes, _):
                // Finder's figure, asked for here rather than by the scan,
                // which the app runs and has no use for it.
                await self.terminal.write(Report.summary(
                    totalKilobytes: found.isEmpty ? nil : totalBytes / 1024,
                    freeBytes: self.engine.freeBytes(),
                ))
            case let .extras(extras):
                self.terminal.write(Report.extras(
                    extras,
                    staleDays: self.engine.config.staleDays,
                    policy: self.engine.policy,
                    style: self.style,
                    command: self.command,
                ))
            case .started,
                 .progress,
                 .android:
                break
            }
        }
        return found
    }

    /// Asks the question `--run` asks without `--yes`: nil on a yes, otherwise
    /// the status to exit with.
    func exitStatusIfDeclined(_ found: [ItemResult]) -> Int32? {
        guard self.terminal.inputIsInteractive else {
            self.terminal.warn("Not deleting without confirmation. Add --yes to confirm.")
            return 1
        }

        self.terminal.write(Report.confirmation(totalKilobytes: found.reduce(0) { $0 + $1.kilobytes }))
        let answer = (self.terminal.readLine() ?? "").trimmingIFSWhitespace()
        guard ["y", "Y", "yes", "YES"].contains(answer) else {
            self.terminal.write("Nothing deleted.\n")
            return 0
        }

        return nil
    }

    /// Deletes each item found, then says how much space that freed.
    func delete(_ found: [ItemResult]) async {
        let before = await self.engine.freeBytes()
        for result in found {
            self.terminal.write(Report.deleting(result))
            let outcome = await self.engine.clean(result, mode: .delete)
            outcome.warnings.forEach(self.terminal.warn)
        }
        await self.terminal.write(Report.done(freeBefore: before, freeAfter: self.engine.freeBytes()))
    }
}
