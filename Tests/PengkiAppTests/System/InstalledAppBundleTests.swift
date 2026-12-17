import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("The app's own file")
struct InstalledAppBundleTests {
    private let temp = TemporaryHome()

    private var applications: URL {
        URL(fileURLWithPath: "\(self.temp.root)/Applications")
    }

    private func app(_ name: String) throws -> URL {
        let url = self.applications.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test
    func `renames in a folder it can write to, not in a read-only one or a translocated copy`() throws {
        let url = try self.app("DevSweep.app")
        let bundle = InstalledAppBundle(url: url)
        #expect(bundle.canRename(url))
        // Writable here, so only the path refuses it.
        let translocated = try self.app("AppTranslocation/0A1B/d/DevSweep.app")
        #expect(!bundle.canRename(translocated))

        let folder = self.applications.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        }
        #expect(!bundle.canRename(url))
    }

    @Test
    func `moves the app, but never onto something already there`() throws {
        let url = try self.app("DevSweep.app")
        let taken = try self.app("Pengki.app")
        let bundle = InstalledAppBundle(url: url)
        #expect(throws: (any Error).self) {
            try bundle.move(url, to: taken)
        }
        #expect(bundle.exists(url) && bundle.exists(taken))

        try FileManager.default.removeItem(at: taken)
        try bundle.move(url, to: taken)
        #expect(!bundle.exists(url))
        #expect(bundle.exists(taken))
    }

    @Test
    func `opens the renamed copy once this one has quit, again until it opens`() throws {
        let running = Process()
        running.executableURL = URL(fileURLWithPath: "/bin/sleep")
        running.arguments = ["0.3"]
        try running.run()
        let opening = try Opening(in: self.temp, waitingFor: running.processIdentifier, failures: 2)

        try opening.run(arguments: ["--one", "--two"], inBackground: false)

        #expect(opening.attempts == Array(repeating: "quit: \(opening.app) --args --one --two", count: 3))
    }

    @Test
    func `opens the renamed copy behind the app in use when asked`() throws {
        let opening = try Opening(in: self.temp, failures: 0)

        try opening.run(arguments: [], inBackground: true)

        #expect(opening.attempts == ["quit: -g \(opening.app) --args"])
    }

    @Test
    func `stops trying to open a copy that never opens`() throws {
        let opening = try Opening(in: self.temp, failures: .max, attempts: 2)

        try opening.run(arguments: [], inBackground: false)

        #expect(opening.attempts.count == 2)
    }
}

/// The real reopening shell, with a script in place of `open` that fails as
/// many times as asked. The script keeps each attempt's arguments and
/// whether the copy waited for had quit by then, and opens nothing.
@MainActor
private struct Opening {
    let app: String
    private let bundle: InstalledAppBundle
    private let log: String

    /// - Parameter copy: the process to wait for; one long gone when nil.
    init(in temp: TemporaryHome, waitingFor copy: Int32? = nil, failures: Int, attempts: Int = 20) throws {
        // No process has an identifier this high.
        let copy = copy ?? 999_999
        self.app = "\(temp.root)/Pengki.app"
        self.log = "\(temp.root)/attempts"
        let tool = "\(temp.root)/open"
        try """
        #!/bin/sh
        if /bin/kill -0 \(copy) 2>/dev/null; then state=running; else state=quit; fi
        echo "$state: $*" >> '\(self.log)'
        [ "$(/usr/bin/wc -l < '\(self.log)')" -gt \(failures) ]
        """.write(toFile: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool)
        self.bundle = InstalledAppBundle(processIdentifier: copy, openTool: tool, attempts: attempts)
    }

    var attempts: [String] {
        let text = (try? String(contentsOfFile: self.log, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    /// Runs the shell to its end.
    func run(arguments: [String], inBackground: Bool) throws {
        let shell = self.bundle.reopening(
            URL(fileURLWithPath: self.app),
            arguments: arguments,
            inBackground: inBackground,
        )
        try shell.run()
        shell.waitUntilExit()
    }
}
