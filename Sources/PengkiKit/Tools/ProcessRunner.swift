import Darwin
public import Foundation

public struct ProcessOutput: Sendable {
    public var status: Int32
    public var standardOutput: Data

    public init(status: Int32, standardOutput: Data = Data()) {
        self.status = status
        self.standardOutput = standardOutput
    }

    public var succeeded: Bool {
        self.status == 0
    }

    /// Standard output as text, with trailing newlines removed like `$(...)` does.
    public var text: String {
        var text = String(decoding: standardOutput, as: UTF8.self)
        while text.hasSuffix("\n") {
            text.removeLast()
        }
        return text
    }
}

/// Runs the command-line tools Pengki depends on.
public protocol ProcessRunning: Sendable {
    /// The executable `name` resolves to through `PATH`, like `command -v`.
    func locate(_ name: String) -> String?
    /// Runs `name` found through `PATH` with standard error closed, and
    /// standard input closed or reading `input`. With `passthrough`, its
    /// output goes to this process's standard output and error instead of
    /// being captured. With `stopsWhenCancelled`, cancelling the task ends
    /// it and every process it started, and returns at once. Nil when it
    /// can't be found or started, or was stopped.
    func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput?
}

extension ProcessRunning {
    public func run(_ name: String, _ arguments: [String]) async -> ProcessOutput? {
        await self.run(name, arguments, input: nil, passthrough: false, stopsWhenCancelled: false)
    }

    public func run(_ name: String, _ arguments: [String], passthrough: Bool) async -> ProcessOutput? {
        await self.run(name, arguments, input: nil, passthrough: passthrough, stopsWhenCancelled: false)
    }

    /// Runs `name` with `input` on its standard input, as a here-document gives it.
    public func run(_ name: String, _ arguments: [String], input: Data) async -> ProcessOutput? {
        await self.run(name, arguments, input: input, passthrough: false, stopsWhenCancelled: false)
    }

    /// Runs `name`, ending it and everything it started when the task is cancelled.
    public func run(_ name: String, _ arguments: [String], stopsWhenCancelled: Bool) async -> ProcessOutput? {
        await self.run(name, arguments, input: nil, passthrough: false, stopsWhenCancelled: stopsWhenCancelled)
    }
}

/// Runs tools found through the `PATH` of the given environment, never through
/// fixed paths, so tests can put stubs in front of `xcrun`, `brew` and the rest.
/// Children get `LC_ALL=C` so their output parses the same in every locale.
public struct LiveProcessRunner: ProcessRunning {
    public let environment: [String: String]

    public init(environment: [String: String]) {
        var environment = environment
        environment["LC_ALL"] = "C"
        self.environment = environment
    }

    public func locate(_ name: String) -> String? {
        if name.contains("/") {
            return Self.isExecutableFile(name) ? name : nil
        }
        let searchPath = self.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        for directory in searchPath.split(separator: ":", omittingEmptySubsequences: false) {
            let candidate = (directory.isEmpty ? "." : String(directory)) + "/" + name
            if Self.isExecutableFile(candidate) {
                return candidate
            }
        }
        return nil
    }

    public func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        guard let executable = locate(name) else {
            return nil
        }

        let child = ChildProcess(
            executable: executable,
            arguments: arguments,
            environment: self.environment,
            input: input,
            passthrough: passthrough,
        )
        guard stopsWhenCancelled else {
            return await child.run()
        }

        return await withTaskCancellationHandler {
            await child.run()
        } onCancel: {
            child.stop()
        }
    }

    private static func isExecutableFile(_ path: String) -> Bool {
        unsafe FileSystem.isRegularFile(path) && access(path, X_OK) == 0
    }
}
