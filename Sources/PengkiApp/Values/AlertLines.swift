/// Lines for an alert's message, however many there are: every one when
/// they're few, or the first few and how many more, so the alert stays short
/// enough to fit the screen. A blank line parts them, so each reads as one
/// even when it wraps.
struct AlertLines {
    let lines: [String]
    /// The most lines that show as they are.
    private let most = 4
    /// What parts one line from the next: a blank line.
    private let gap = "\n\n"

    init(_ lines: [String]) {
        self.lines = lines
    }

    /// Whether the text leaves some of the lines out.
    var isShortened: Bool {
        self.lines.count > self.most
    }

    var text: String {
        guard self.isShortened else {
            return self.whole
        }

        let shown = self.lines.prefix(self.most - 1)
        return (shown + ["And \(self.lines.count - shown.count) more."]).joined(separator: self.gap)
    }

    /// Every line, however many: for a list that scrolls, as Show All's does.
    var whole: String {
        self.lines.joined(separator: self.gap)
    }
}
