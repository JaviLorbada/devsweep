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
    ], [Simulator.Action.delete, .erase])
    func `deletes or erases only a shut-down device in its own set`(
        device: (Simulator.DeviceSet, String, [String]?), action: Simulator.Action,
    ) async throws {
        let (set, id, setArguments) = device
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        mac.tools.stubDeviceSets()
        let simulator = self.simulator(id, in: set)
        let done = try await mac.engine().perform(action, on: simulator)
        #expect(done == (setArguments != nil))
        guard let setArguments else {
            #expect(!mac.tools.log.calls.contains { $0.contains(" \(action.rawValue) ") })
            return
        }

        let prefix = ["xcrun", "simctl"] + setArguments
        let command = prefix + [action.rawValue, id]
        #expect(mac.tools.log.calls == [
            (prefix + ["list", "devices", "-j"]).joined(separator: " "),
            command.joined(separator: " "),
        ])
        let runner = RecordingRunner(output: "")
        let udid = try #require(UUID(uuidString: id))
        #expect(await LiveSimctlClient(runner: runner).perform(action, on: udid, in: set))
        #expect(runner.calls == [command])
    }

    @Test
    func `deletes each shut-down device in a list and counts them`() async throws {
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        mac.tools.stubDeviceSets()
        let previews = "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C"
        let testing = "4A6C8E0B-2D4F-4A6C-8E0B-2D4F6A8C0E2B"
        let simulators = [
            self.simulator(previews, in: .previews),
            self.simulator(testing, in: .testing),
            self.simulator(testing, in: .previews), // Not in that set.
        ]
        #expect(try await mac.engine().perform(.delete, on: simulators) == 2)
        #expect(mac.tools.log.calls.filter { $0.contains(" delete ") } == [
            "xcrun simctl --set previews delete \(previews)",
            "xcrun simctl --set testing delete \(testing)",
        ])
    }

    private func simulator(_ id: String, in set: Simulator.DeviceSet) -> Simulator {
        Simulator(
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
    }
}
