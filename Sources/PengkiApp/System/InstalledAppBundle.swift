import Foundation

/// This copy of the app on disk. `FileManager` renames it, failing rather
/// than replacing anything. A shell waits for this copy to quit, then opens
/// the renamed one, so the two never run at once.
@MainActor
struct InstalledAppBundle: AppBundleMoving {
    /// Waits up to a minute for the process to quit, then opens the app
    /// with the arguments left, in the background (`open -g`) when asked.
    private static let reopen = """
    pid=$1 app=$2 place=$3
    shift 3
    tries=0
    while /bin/kill -0 "$pid" 2>/dev/null && [ "$tries" -lt 600 ]; do
        /bin/sleep 0.1
        tries=$((tries + 1))
    done
    if [ "$place" = background ]; then
        exec /usr/bin/open -g "$app" --args "$@"
    fi
    exec /usr/bin/open "$app" --args "$@"
    """

    let url: URL
    private let processIdentifier: Int32

    init(
        url: URL = Bundle.main.bundleURL,
        processIdentifier: Int32 = ProcessInfo.processInfo.processIdentifier,
    ) {
        self.url = url
        self.processIdentifier = processIdentifier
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
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        let place = inBackground ? "background" : "front"
        let path = url.path(percentEncoded: false)
        shell.arguments = ["-c", Self.reopen, "reopen", String(self.processIdentifier), path, place] + arguments
        shell.standardInput = FileHandle.nullDevice
        shell.standardOutput = FileHandle.nullDevice
        shell.standardError = FileHandle.nullDevice
        try shell.run()
    }
}
