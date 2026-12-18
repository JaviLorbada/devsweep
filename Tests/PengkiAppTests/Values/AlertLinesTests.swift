import Testing
@testable import PengkiApp

@Suite("An alert's lines")
struct AlertLinesTests {
    @Test
    func `up to four lines show as they are`() {
        let lines = AlertLines(["a", "b", "c", "d"])
        #expect(lines.text == "a\nb\nc\nd")
        #expect(!lines.isShortened)
    }

    @Test
    func `more show the first three, and how many more`() {
        let lines = AlertLines(["a", "b", "c", "d", "e"])
        #expect(lines.text == "a\nb\nc\nAnd 2 more.")
        #expect(lines.isShortened)
    }
}
