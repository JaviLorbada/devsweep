import Foundation
import Testing
@testable import DevSweepKit

struct SimulatorRemovalTests {
    @Test(arguments: [
        (Simulator.DeviceSet.default, "5B0C5E2A-0D7E-4F7B-8C9A-3E1F2A4B6C8D", [] as [String]?),
        (.previews, "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C", ["--set", "previews"]),
        (.testing, "4A6C8E0B-2D4F-4A6C-8E0B-2D4F6A8C0E2B", ["--set", "testing"]),
        (.default, "all", nil),
        (.default, "unavailable", nil),
        (.default, "--help", nil),
        (.default, "79CDB9F9-4BD5-4272-A90E-ADDD1FB2A156", nil), // Booted.
        (.default, "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C", nil), // In previews.
    ])
    func `deletes only a shut-down device in its own set`(
        set: Simulator.DeviceSet, id: String, setArguments: [String]?,
    ) async throws {
        let home = FakeHome()
        let tools = FakeTools(home: home)
        tools.stubRuntimes()
        tools.stubDeviceSets()
        let simulator = Simulator(
            id: id,
            name: "iPhone",
            runtime: "iOS 27",
            state: "Shutdown",
            kilobytes: 1,
            lastUsedDay: nil,
            daysSinceUsed: nil,
            deviceSet: set,
            isAvailable: true,
        )
        let removed = try await engine(home, tools).removeSimulator(simulator)
        #expect(removed == (setArguments != nil))
        guard let setArguments else {
            #expect(!tools.log.calls.contains { $0.contains(" delete ") })
            return
        }

        let prefix = ["xcrun", "simctl"] + setArguments
        let command = prefix + ["delete", id]
        #expect(tools.log.calls == [
            (prefix + ["list", "devices", "-j"]).joined(separator: " "),
            command.joined(separator: " "),
        ])
        let runner = RecordingRunner(output: "")
        let udid = try #require(UUID(uuidString: id))
        #expect(await LiveSimctlClient(runner: runner).deleteSimulator(udid, in: set))
        #expect(runner.calls == [command])
    }
}
