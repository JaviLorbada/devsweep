import Testing
@testable import PengkiApp

@Suite("An alert's lines")
struct AlertLinesTests {
    @Test
    func `one line shows as it is`() {
        let lines = AlertLines(["a"])
        #expect(lines.text == "a")
        #expect(lines.whole == "a")
    }

    @Test
    func `up to four lines show as they are, a blank line apart`() {
        let lines = AlertLines(["a", "b", "c", "d"])
        #expect(lines.text == "a\n\nb\n\nc\n\nd")
        #expect(!lines.isShortened)
    }

    @Test
    func `more show the first three, and how many more, a blank line apart`() {
        let lines = AlertLines(["a", "b", "c", "d", "e"])
        #expect(lines.text == "a\n\nb\n\nc\n\nAnd 2 more.")
        #expect(lines.isShortened)
    }

    @Test
    func `the whole list holds every line, a blank line apart`() {
        let lines = AlertLines(["a", "b", "c", "d", "e"])
        #expect(lines.whole == "a\n\nb\n\nc\n\nd\n\ne")
    }

    @Test
    func `a line that runs to several keeps them together, apart from the next`() {
        let lines = AlertLines(["Skipped DerivedData: Xcode is open.\nQuit it and clean again.", "b"])
        #expect(lines.text == "Skipped DerivedData: Xcode is open.\nQuit it and clean again.\n\nb")
    }
}
