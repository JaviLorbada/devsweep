/// Lines for an alert's message, however many there are: every one when
/// they're few, or the first few and how many more, so the alert stays short
/// enough to fit the screen.
struct AlertLines {
    let lines: [String]
    /// The most lines that show as they are.
    private let most = 4

    init(_ lines: [String]) {
        self.lines = lines
    }

    /// Whether the text leaves some of the lines out.
    var isShortened: Bool {
        self.lines.count > self.most
    }

    var text: String {
        guard self.isShortened else {
            return self.lines.joined(separator: "\n")
        }

        let shown = self.lines.prefix(self.most - 1)
        return (shown + ["And \(self.lines.count - shown.count) more."]).joined(separator: "\n")
    }
}
