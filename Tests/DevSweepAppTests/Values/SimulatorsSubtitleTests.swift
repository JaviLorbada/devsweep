import Testing
@testable import DevSweepApp

@Suite("Simulators subtitle")
struct SimulatorsSubtitleTests {
    @Test
    func `it sums the simulators, and what the flagged ones hold`() {
        let tail = " DevSweep never removes these on its own."
        #expect(SimulatorsSubtitle(simulators: sampleSimulators, staleDays: 90, isLoading: false).text
            == "27.2 GB in 7 simulators; the 2 unused for 90 days hold 6.4 GB." + tail)
        #expect(SimulatorsSubtitle(simulators: sampleSimulators, staleDays: 30, isLoading: false).text
            == "27.2 GB in 7 simulators; the 4 unused for 30 days hold 15.8 GB." + tail)
        #expect(SimulatorsSubtitle(simulators: Array(sampleSimulators.prefix(3)), staleDays: 90, isLoading: false).text
            == "23.9 GB in 3 simulators; the one unused for 90 days holds 6.4 GB." + tail)
        #expect(SimulatorsSubtitle(simulators: [sampleSimulators[0]], staleDays: 90, isLoading: false).text
            == "10.3 GB in 1 simulator." + tail)
    }

    @Test
    func `it says they are being listed until a scan lists them`() {
        #expect(SimulatorsSubtitle(simulators: nil, staleDays: 90, isLoading: true).text == "Listing simulators")
        #expect(SimulatorsSubtitle(simulators: nil, staleDays: 90, isLoading: false).text.isEmpty)
    }
}
