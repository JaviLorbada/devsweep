import Foundation

/// This copy of the app on disk. `FileManager` renames it, failing rather
/// than replacing anything. A shell waits for this copy to quit, then opens
/// the renamed one, so the two never run at once.
@MainActor
struct InstalledAppBundle: AppBundleMoving {
    /// Waits up to a minute for the process to quit, then opens the app
    /// with the arguments left, in the background (`open -g`) when asked.
    ///
    /// For a moment after the process is gone, macOS can still count the app
    /// as running, and `open` fails (error -600) without opening anything. So
    /// it tries again every half second, until it opens or the attempts run
    /// out. Not `open -n`: if the person opened the app meanwhile, that would
    /// leave two copies running.
    private static let reopen = """
    pid=$1 attempts=$2 open=$3 app=$4 place=$5
    shift 5
    tries=0
    while /bin/kill -0 "$pid" 2>/dev/null && [ "$tries" -lt 600 ]; do
        /bin/sleep 0.1
        tries=$((tries + 1))
    done
    background=
    [ "$place" != background ] || background=-g
    tries=1
    until "$open" $background "$app" --args "$@" || [ "$tries" -ge "$attempts" ]; do
        /bin/sleep 0.5
        tries=$((tries + 1))
    done
    """

    let url: URL
    private let processIdentifier: Int32
    private let openTool: String
    private let attempts: Int

    /// - Parameters:
    ///   - processIdentifier: the copy to wait for.
    ///   - openTool: what opens the renamed copy; a test's own script there.
    ///   - attempts: how many times it tries to.
    init(
        url: URL = Bundle.main.bundleURL,
        processIdentifier: Int32 = ProcessInfo.processInfo.processIdentifier,
        openTool: String = "/usr/bin/open",
        attempts: Int = 20,
    ) {
        self.url = url
        self.processIdentifier = processIdentifier
        self.openTool = openTool
        self.attempts = attempts
    }

    func canRename(_ url: URL) -> Bool {
        let folder = url.deletingLastPathComponent()
        // A translocated copy runs from a read-only mount, which the checks
        // below refuse as well; its path says so before any of them.
        guard !url.path(percentEncoded: false).contains("/AppTranslocation/") else {
            return false
        }

        let readOnly = (try? folder.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? true
        return !readOnly && FileManager.default.isWritableFile(atPath: folder.path(percentEncoded: false))
    }

    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    func move(_ url: URL, to destination: URL) throws {
        try FileManager.default.moveItem(at: url, to: destination)
    }

    func relaunch(_ url: URL, arguments: [String], inBackground: Bool) throws {
        try self.reopening(url, arguments: arguments, inBackground: inBackground).run()
    }

    /// The shell `relaunch` starts, which outlives this copy.
    func reopening(_ url: URL, arguments: [String], inBackground: Bool) -> Process {
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        let place = inBackground ? "background" : "front"
        let path = url.path(percentEncoded: false)
        shell.arguments = [
            "-c", Self.reopen, "reopen",
            String(self.processIdentifier), String(self.attempts), self.openTool, path, place,
        ] + arguments
        shell.standardInput = FileHandle.nullDevice
        shell.standardOutput = FileHandle.nullDevice
        shell.standardError = FileHandle.nullDevice
        return shell
    }
}
