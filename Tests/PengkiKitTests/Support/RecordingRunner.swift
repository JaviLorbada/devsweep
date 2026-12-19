import Foundation
import Synchronization
@testable import PengkiKit

/// Answers every run with the same output, and keeps what it was asked.
final class RecordingRunner: ProcessRunning {
    private let output: String
    private let recorded = Mutex<(calls: [[String]], inputs: [Data])>(([], []))

    init(output: String) {
        self.output = output
    }

    var calls: [[String]] {
        self.recorded.withLock { $0.calls }
    }

    var inputs: [Data] {
        self.recorded.withLock { $0.inputs }
    }

    func locate(_ name: String) -> String? {
        name
    }

    func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        self.recorded.withLock { recorded in
            recorded.calls.append([name] + arguments)
            if let input {
                recorded.inputs.append(input)
            }
        }
        return ProcessOutput(status: 0, standardOutput: Data(self.output.utf8))
    }
}
