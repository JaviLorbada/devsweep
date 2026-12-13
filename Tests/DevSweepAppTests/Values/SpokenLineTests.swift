import Testing
@testable import DevSweepApp

@Suite("Spoken line")
struct SpokenLineTests {
    @Test
    func `it names the line, then its size, what the line says of it and whether it is marked`() {
        let line = SpokenLine(name: "kite-1", size: "26 MB", details: ["built 2026-10-19"], marked: false)
        #expect(line.label == "kite-1")
        #expect(line.value == "26 MB, built 2026-10-19, not marked")
        #expect(SpokenLine(name: "kite-1", size: "26 MB", details: [], marked: true).value == "26 MB, marked")
    }

    @Test
    func `it leaves out empty details, and marks on a line that can't be ticked`() {
        let line = SpokenLine(name: "3 more projects", size: "20.9 GB", details: ["", nil], marked: nil)
        #expect(line.value == "20.9 GB")
    }
}
