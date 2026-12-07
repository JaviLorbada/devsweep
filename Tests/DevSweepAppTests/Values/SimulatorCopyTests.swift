import DevSweepKit
import Testing
@testable import DevSweepApp

@Suite("Simulator copy")
struct SimulatorCopyTests {
    @Test
    func `a flagged simulator's badge says how long it has gone unused`() {
        #expect(sampleSimulators[2].badge(staleDays: 90) == "98 days unused")
        #expect(sampleSimulators[3].badge(staleDays: 90) == nil)
        #expect(sampleSimulators[3].badge(staleDays: 30) == "30 days unused")
        #expect(sampleSimulators[0].badge(staleDays: 1) == "1 day unused")
        #expect(sampleSimulators[5].badge(staleDays: 0) == nil, "never used")
    }

    @Test
    func `one whose runtime is gone says so first, and what removes it`() {
        let gone = sampleSimulators[6]
        #expect(gone.badge(staleDays: 90) == "runtime gone")
        #expect(gone.badge(staleDays: 1000) == "runtime gone")
        #expect(gone.status(staleDays: 90) == "runtime gone")
        #expect(gone.accessibilityLabel(staleDays: 90) == "iPhone 17, 8 MB, runtime gone")
        #expect(Simulator.DeviceSet.default.whatHappensWithoutRuntime == "Its runtime is gone, so it can't run. "
            + "The Overview's Simulators item removes it, with xcrun simctl delete unavailable.")
        for set in [Simulator.DeviceSet.previews, .testing] {
            #expect(set.whatHappensWithoutRuntime == "Its runtime is gone, so it can't run. "
                + "You can delete it here. The Overview cleans only the default device set.")
        }
    }

    @Test
    func `each sheet says what goes, and erasing says the device stays`() {
        let simulator = sampleSimulators[0]
        #expect(Simulator.Action.delete.question(simulator) == "Delete iPhone 18 Pro Max?")
        #expect(Simulator.Action.delete.confirmation == Simulator.Action.delete.title)
        #expect(Simulator.Action.erase.title == "Erase All Content and Settings")
        #expect(Simulator.Action.erase.question(simulator)
            == "Erase all content and settings on iPhone 18 Pro Max?")
        #expect(Simulator.Action.erase.confirmation == "Erase")
        #expect(Simulator.Action.erase.warning == "Its apps, their data and its settings go, "
            + "as if it were new. The simulator itself stays. This can't be undone.")
        #expect(Simulator.Action.erase.failure
            == "Couldn’t erase this simulator. Scan again to check its current state.")
    }

    @Test
    func `a row names the runtime, and the set when Xcode made it on its own`() {
        #expect(sampleSimulators[0].detail == "iOS 27.1")
        #expect(sampleSimulators[3].detail == "iOS 27.1, for previews")
        #expect(sampleSimulators[4].detail == "iOS 27.1, for tests")
    }

    @Test
    func `the inspector says when it was last used`() {
        #expect(sampleSimulators[2].usage == "Last used on 2026-07-08, 98 days ago.")
        #expect(sampleSimulators[0].usage == "Last used on 2026-10-13, 1 day ago.")
        #expect(sampleSimulators[5].usage == "Never used.")
    }

    @Test
    func `a row says when it was last used, and reads its name, size and badge aloud`() {
        #expect(sampleSimulators[2].lastUse == "used 2026-07-08")
        #expect(sampleSimulators[5].lastUse == "never used")
        #expect(sampleSimulators[2].accessibilityLabel(staleDays: 90) == "iPhone Air, 6.4 GB, 98 days unused")
        #expect(sampleSimulators[1].accessibilityLabel(staleDays: 90) == "iPhone 16 Pro, 7.2 GB")
    }

    @Test
    func `the inspector says why a flagged one is flagged, and how the others are used`() {
        #expect(sampleSimulators[2].usageHeading(staleDays: 90) == "Why it is flagged")
        #expect(sampleSimulators[1].usageHeading(staleDays: 90) == "Usage")
        #expect(sampleSimulators[1].usageHeading(staleDays: 30) == "Why it is flagged")
    }

    @Test
    func `its status is how it looks, then simctl's state in words`() {
        #expect(sampleSimulators[2].status(staleDays: 90) == "looks unused")
        #expect(sampleSimulators[1].status(staleDays: 90) == "shut down")
        #expect(sampleSimulators[0].status(staleDays: 90) == "booted")
        #expect(sampleSimulators[5].status(staleDays: 90) == "shut down")
        let odd = Simulator(named: "Odd", state: "Shutting Down", kilobytes: 1, daysAgo: nil)
        #expect(odd.status(staleDays: 90) == "shutting down")
    }

    @Test
    func `each set says where its simulators come from`() {
        #expect(Simulator.DeviceSet.default.kind == "Simulator")
        #expect(Simulator.DeviceSet.previews.kind == "Previews simulator")
        #expect(Simulator.DeviceSet.testing.kind == "Test clone")
        for set in Simulator.DeviceSet.allCases {
            #expect(!set.origin.isEmpty)
        }
        #expect(Simulator.DeviceSet.previews.origin.contains("SwiftUI previews"))
        #expect(Simulator.DeviceSet.testing.origin.contains("in parallel"))
    }
}
