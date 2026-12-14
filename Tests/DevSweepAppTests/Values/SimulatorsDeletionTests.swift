import DevSweepKit
import Testing
@testable import DevSweepApp

@Suite("Deleting the previews and tests simulators")
struct SimulatorsDeletionTests {
    @Test
    func `the sheet counts and sizes what goes, and names the booted ones that stay`() {
        let one = SimulatorsDeletion([sampleSimulators[3]])
        #expect(one.question == "Delete 1 simulator for previews and tests?")
        #expect(one.skippedNote == nil)

        let booted = ["iPhone 18 Pro", "iPad Pro", "iPhone Air"].map {
            Simulator(named: $0, state: "Booted", kilobytes: 1, daysAgo: 0, set: .previews)
        }
        let deletion = SimulatorsDeletion([sampleSimulators[3], booted[0], sampleSimulators[4]])
        #expect(deletion.simulators == [sampleSimulators[3], sampleSimulators[4]])
        #expect(deletion.question == "Delete 2 simulators for previews and tests?")
        #expect(deletion.size == "3.2 GB")
        #expect(deletion.skippedNote == "iPhone 18 Pro is booted, so it stays.")
        #expect(SimulatorsDeletion(booted).skippedNote
            == "iPhone 18 Pro, iPad Pro and iPhone Air are booted, so they stay.")
    }
}
