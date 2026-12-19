import Darwin
import Foundation
import Synchronization

/// One run of a tool, which can be stopped. Foundation starts each tool as
/// the leader of a process group of its own, so stopping it reaches the
/// processes it started too, such as the ruby and git brew starts.
final class ChildProcess: Sendable {
    private struct State {
        var waiting: CheckedContinuation<ProcessOutput?, Never>?
        var processGroup: pid_t?
        var stopped = false
    }

    private let executable: String
    private let arguments: [String]
    private let environment: [String: String]
    private let input: Data?
    private let passthrough: Bool
    /// How long the processes get to exit on SIGTERM, which lets git remove
    /// its lock files, before SIGKILL ends whatever is left.
    private let grace = DispatchTimeInterval.seconds(1)
    private let state = Mutex(State())

    init(executable: String, arguments: [String], environment: [String: String], input: Data?, passthrough: Bool) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.input = input
        self.passthrough = passthrough
    }

    /// What the tool printed and how it exited, once it has exited and its
    /// output is read to the end. Nil when it can't start, or at once when
    /// it is stopped: a process it started may hold the output open.
    func run() async -> ProcessOutput? {
        await withCheckedContinuation { continuation in
            let stopped = self.state.withLock { state in
                if !state.stopped {
                    state.waiting = continuation
                }
                return state.stopped
            }
            guard !stopped else {
                continuation.resume(returning: nil)
                return
            }

            DispatchQueue.global(qos: .userInitiated).async {
                let output = self.launch()
                let waiting = self.state.withLock { $0.waiting.take() }
                waiting?.resume(returning: output)
            }
        }
    }

    /// Ends the tool and every process in its group, and makes `run` return nil.
    func stop() {
        let (waiting, processGroup) = self.state.withLock { state in
            state.stopped = true
            return (state.waiting.take(), state.processGroup)
        }
        waiting?.resume(returning: nil)
        if let processGroup {
            self.end(processGroup)
        }
    }

    private func launch() -> ProcessOutput? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: self.executable)
        process.arguments = self.arguments
        process.environment = self.environment
        let inputPipe = self.input.map { _ in Pipe() }
        process.standardInput = inputPipe ?? FileHandle.nullDevice
        let pipe = Pipe()
        if !self.passthrough {
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
        }
        do {
            try process.run()
        } catch {
            return nil
        }
        let stopped = self.state.withLock { state in
            state.processGroup = process.processIdentifier
            return state.stopped
        }
        if stopped {
            self.end(process.processIdentifier)
        }
        if let inputPipe, let input {
            // Written from another thread, so a large input can't block on
            // a full pipe while its output goes unread. A tool that exits
            // without reading it, as a test's stub may, makes the write
            // fail rather than raise SIGPIPE.
            _ = fcntl(inputPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            DispatchQueue.global(qos: .userInitiated).async {
                try? inputPipe.fileHandleForWriting.write(contentsOf: input)
                try? inputPipe.fileHandleForWriting.close()
            }
        }
        let data = self.passthrough ? Data() : pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return ProcessOutput(status: process.terminationStatus, standardOutput: data)
    }

    /// SIGTERM to the group, then SIGKILL once the grace has passed.
    private func end(_ processGroup: pid_t) {
        killpg(processGroup, SIGTERM)
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + self.grace) {
            killpg(processGroup, SIGKILL)
        }
    }
}
