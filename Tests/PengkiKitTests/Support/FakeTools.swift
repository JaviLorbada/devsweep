import Foundation
import Synchronization
@testable import PengkiKit

/// Every call a fake tool receives, like the bats suite's stub log.
final class CallLog: Sendable {
    private let entries = Mutex<[String]>([])

    func record(_ call: String) {
        self.entries.withLock { $0.append(call) }
    }

    var calls: [String] {
        self.entries.withLock { $0 }
    }

    func contains(_ call: String) -> Bool { self.calls.contains(call) }
}

/// Fake tools for one test. Nothing here runs simctl, brew, pgrep, defaults
/// or xcode-select. Git is the real one, run against the fake home, the way
/// the bats suite runs it.
final class FakeTools: @unchecked Sendable {
    let log = CallLog()
    var simctl: FakeSimctl
    var brew: FakeBrew
    var customDerivedData = ""
    var selectedDeveloperDirectory = ""
    var running: Set<DeveloperApp> = []
    var lastUsed: [String: Date] = [:]
    /// Finder's free space in bytes, nil to fall back to `df`'s figure.
    var freeBytes: Int64?
    var gitEnvironment: [String: String]
    /// Replaces git with an answer, nil meaning git failed.
    var gitAnswer: (@Sendable (String, String) async -> String?)?
    let trashFolder: String

    init(home: FakeHome) {
        self.simctl = FakeSimctl(log: self.log)
        self.brew = FakeBrew(log: self.log)
        self.gitEnvironment = home.environment
        self.trashFolder = home.path(".Trash")
    }

    var tools: Tools {
        let gitClient: any GitClient = self.gitAnswer.map { FakeGit(log: self.log, answer: $0) }
            ?? LoggingGit(
                log: self.log,
                live: LiveGitClient(runner: LiveProcessRunner(environment: self.gitEnvironment)),
            )
        return Tools(
            simctl: self.simctl,
            brew: self.brew,
            xcodeDefaults: FakeDefaults(log: self.log, value: self.customDerivedData),
            xcodeSelect: FakeXcodeSelect(log: self.log, value: self.selectedDeveloperDirectory),
            git: gitClient,
            runningApps: FakeRunningApps(log: self.log, running: self.running),
            lastUsedDates: FakeLastUsed(dates: self.lastUsed),
            trash: LoggingTrash(trash: FolderTrash(folder: self.trashFolder), log: self.log),
            freeSpace: FakeFreeSpace(bytes: self.freeBytes),
        )
    }

    /// Makes simctl report two runtimes: iOS 27.0 used today with two
    /// simulators, and iOS 17.5 last used in 2020 with none.
    func stubRuntimes(now: Date = Date()) {
        let today = ISO8601DateFormatter().string(from: now)
        let runtimes = Fixture("simctl-runtimes.json").text.replacing("$TODAY", with: today)
        self.simctl.runtimes = Data(runtimes.utf8)
        self.simctl.devices[.default] = Fixture("simctl-devices.json").data
    }

    /// Makes simctl list a preview device and a test clone in its other sets.
    func stubDeviceSets() {
        self.simctl.devices[.previews] = Fixture("simctl-devices-previews.json").data
        self.simctl.devices[.testing] = Fixture("simctl-devices-testing.json").data
    }
}

struct FakeSimctl: SimctlClient {
    let log: CallLog
    var installed = true
    /// What `simctl list devices unavailable` prints.
    var listing = ""
    var runtimes: Data?
    /// What `simctl list devices -j` prints for each device set.
    var devices: [Simulator.DeviceSet: Data] = [:]
    var deleteSucceeds = true
    /// Runs when `simctl delete unavailable` is called.
    var onDelete: @Sendable () -> Void = {}

    var isAvailable: Bool {
        self.installed
    }

    func unavailableDevicesListing() async -> String {
        self.log.record("xcrun simctl list devices unavailable")
        return self.listing
    }

    func runtimesJSON() async -> Data? {
        self.log.record("xcrun simctl runtime list -j")
        return self.runtimes
    }

    func devicesJSON(in set: Simulator.DeviceSet) async -> Data? {
        self.log.record((["xcrun", "simctl"] + set.simctlArguments + ["list", "devices", "-j"]).joined(separator: " "))
        return self.devices[set]
    }

    func deleteUnavailable() async -> Bool {
        self.log.record("xcrun simctl delete unavailable")
        self.onDelete()
        return self.deleteSucceeds
    }

    func deleteRuntime(_ id: String) async -> Bool {
        self.log.record("xcrun simctl runtime delete \(id)")
        return self.deleteSucceeds
    }

    func perform(_ action: Simulator.Action, on udid: UUID, in set: Simulator.DeviceSet) async -> Bool {
        self.log
            .record(
                (["xcrun", "simctl"] + set.simctlArguments + [action.rawValue, udid.uuidString])
                    .joined(separator: " "),
            )
        return self.deleteSucceeds
    }
}

struct FakeBrew: BrewClient {
    let log: CallLog
    var installed = true
    var dryRun = ""
    /// False makes the dry run wait until it is cancelled, as a brew stuck
    /// on something would.
    var answers = true
    var cleanupSucceeds = true

    var isAvailable: Bool {
        self.installed
    }

    func cleanupDryRun() async -> String {
        self.log.record("brew cleanup --prune=all --dry-run")
        if !self.answers {
            try? await Task.sleep(for: .seconds(3600))
        }
        return self.dryRun
    }

    func cleanup() async -> Bool {
        self.log.record("brew cleanup --prune=all")
        return self.cleanupSucceeds
    }
}

struct FakeDefaults: XcodeDefaultsReading {
    let log: CallLog
    let value: String

    func customDerivedDataLocation() async -> String {
        self.log.record("defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation")
        return self.value
    }
}

struct FakeXcodeSelect: XcodeSelectReading {
    let log: CallLog
    let value: String

    func selectedDeveloperDirectory() async -> String {
        self.log.record("xcode-select -p")
        return self.value
    }
}

struct FakeRunningApps: RunningAppsChecking {
    let log: CallLog
    let running: Set<DeveloperApp>

    func isRunning(_ app: DeveloperApp) async -> Bool {
        self.log.record("pgrep -xq \(app.rawValue)")
        return self.running.contains(app)
    }
}

struct FakeFreeSpace: FreeSpaceReading {
    let bytes: Int64?
    func availableBytes(on path: String) async -> Int64? { self.bytes }
}

struct FakeLastUsed: LastUsedDateReading {
    let dates: [String: Date]

    func lastUsedDate(of path: String) -> Date? { self.dates[path] }
}

struct LoggingGit: GitClient {
    let log: CallLog
    let live: LiveGitClient

    func trackedFiles(in directory: String, named name: String) async -> String? {
        self.log.record("git -C \(directory) ls-files -- \(name)")
        return await self.live.trackedFiles(in: directory, named: name)
    }

    func worktreeList(in directory: String) async -> String? {
        self.log.record("git -C \(directory) worktree list --porcelain")
        return await self.live.worktreeList(in: directory)
    }

    func status(in directory: String) async -> String? {
        self.log.record("git -C \(directory) status --porcelain")
        return await self.live.status(in: directory)
    }

    func refsContainingHead(in directory: String) async -> String? {
        self.log.record("git -C \(directory) for-each-ref --contains HEAD")
        return await self.live.refsContainingHead(in: directory)
    }

    func headCommitTime(in directory: String) async -> String? {
        self.log.record("git -C \(directory) log -1 --format=%ct")
        return await self.live.headCommitTime(in: directory)
    }

    func removeWorktree(_ path: String, from repository: String) async -> Bool {
        self.log.record("git -C \(repository) worktree remove \(path)")
        return await self.live.removeWorktree(path, from: repository)
    }
}

struct FakeGit: GitClient {
    let log: CallLog
    let answer: @Sendable (String, String) async -> String?

    func trackedFiles(in directory: String, named name: String) async -> String? {
        self.log.record("git -C \(directory) ls-files -- \(name)")
        return await self.answer(directory, name)
    }

    // Answers only `ls-files`; everything else fails, as a broken git would.
    func worktreeList(in directory: String) async -> String? { nil }
    func status(in directory: String) async -> String? { nil }
    func refsContainingHead(in directory: String) async -> String? { nil }
    func headCommitTime(in directory: String) async -> String? { nil }
    func removeWorktree(_ path: String, from repository: String) async -> Bool { false }
}

/// A Trash inside the fake home, so tests never touch the real one.
struct LoggingTrash: TrashService {
    let trash: FolderTrash
    let log: CallLog

    func trash(_ path: String) throws -> String {
        let destination = try trash.trash(path)
        self.log.record("trash \(path)")
        return destination
    }

    func putBack(_ trashed: String, to original: String) throws {
        try self.trash.putBack(trashed, to: original)
        self.log.record("put back \(original)")
    }
}

/// Captures what a command line session writes, with standard output and
/// error kept apart and also merged in order like bats `run` sees them.
final class BufferTerminal: Terminal, @unchecked Sendable {
    private let state = Mutex<(out: String, err: String, merged: String, input: [String])>(("", "", "", []))
    let inputIsInteractive: Bool
    let outputIsInteractive: Bool

    init(input: [String]? = nil, outputIsInteractive: Bool = false) {
        self.inputIsInteractive = input != nil
        self.outputIsInteractive = outputIsInteractive
        self.state.withLock { $0.input = input ?? [] }
    }

    func write(_ text: String) {
        self.state.withLock { $0.out += text; $0.merged += text }
    }

    func warn(_ message: String) {
        self.state.withLock { $0.err += "devclean: \(message)\n"; $0.merged += "devclean: \(message)\n" }
    }

    func readLine() -> String? {
        self.state.withLock { $0.input.isEmpty ? nil : $0.input.removeFirst() }
    }

    var standardOutput: String {
        self.state.withLock { $0.out }
    }

    var standardError: String {
        self.state.withLock { $0.err }
    }

    /// Both streams in the order written, as bats `run` captures them.
    var output: String {
        self.state.withLock { $0.merged }
    }
}

/// What one command line session did.
struct SessionResult {
    let status: Int32
    let terminal: BufferTerminal

    var output: String {
        self.terminal.output
    }

    var standardOutput: String {
        self.terminal.standardOutput
    }

    var standardError: String {
        self.terminal.standardError
    }

    var lines: [String] {
        self.output.components(separatedBy: "\n")
    }
}

extension String {
    /// Like the bats glob `*"a"*"b"*`: each part appears after the previous one.
    func containsInOrder(_ parts: String...) -> Bool {
        var rest = self[...]
        for part in parts {
            guard let range = rest.range(of: part) else {
                return false
            }

            rest = rest[range.upperBound...]
        }
        return true
    }
}
