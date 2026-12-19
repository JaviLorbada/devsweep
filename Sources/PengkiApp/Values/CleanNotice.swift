import PengkiKit

/// What the window says after a clean, or a put back, that left something
/// alone. However much that is, the alert stays a few lines long, so it fits
/// the screen; the whole list waits behind Show All.
enum CleanNotice: Hashable, Identifiable {
    /// Xcode or Simulator didn't quit when asked, so nothing was cleaned.
    case notQuit([DeveloperApp])
    /// Xcode or Simulator opened after the question, so nothing was cleaned.
    case appsOpen(Set<DeveloperApp>)
    /// A scan, or another clean, took the rows between the question and the
    /// answer, so nothing was cleaned: said, not silently dropped.
    case rowsTaken
    /// What a clean left alone. A few lines show as they are; more show a
    /// line an item, and the list has them all.
    case leftAlone([LeftAlone])
    /// The folders a put back couldn't move back.
    case notPutBack([String])

    var id: Self {
        self
    }

    /// Whether there's nothing to say: a clean or a put back left nothing alone.
    var isEmpty: Bool {
        switch self {
        case let .leftAlone(items):
            items.allSatisfy(\.lines.isEmpty)
        case let .notPutBack(folders):
            folders.isEmpty
        case .notQuit,
             .appsOpen,
             .rowsTaken:
            false
        }
    }

    var title: String {
        switch self {
        case let .notQuit(apps):
            "\(apps.map(\.rawValue).joined(separator: " and ")) didn't quit"
        case .appsOpen,
             .rowsTaken:
            "Nothing was cleaned"
        case .leftAlone:
            "Some things were left alone"
        case .notPutBack:
            "Some folders couldn't be put back"
        }
    }

    var message: String {
        switch self {
        case .notQuit:
            return "Nothing was cleaned. Quit them yourself, for example after saving your work, and clean again."
        case let .appsOpen(running):
            return StatusText.runningApps(running)
        case .rowsTaken:
            return "A scan started before you answered. Clean again once it's done."
        case let .leftAlone(items):
            let lines = AlertLines(items.flatMap(\.lines))
            guard lines.isShortened else {
                return lines.text
            }

            return AlertLines(items.filter { !$0.lines.isEmpty }.map(\.summary)).text
        case let .notPutBack(folders):
            return "Something now stands where they were, or the folder that held them changed. They are still "
                + "in the Trash:\n\n" + AlertLines(folders).text
        }
    }

    /// Every line, when the message has only the first few or sums them up;
    /// empty when it says everything.
    var list: [String] {
        let lines = switch self {
        case let .leftAlone(items):
            AlertLines(items.flatMap(\.lines))
        case let .notPutBack(folders):
            AlertLines(folders)
        case .notQuit,
             .appsOpen,
             .rowsTaken:
            AlertLines([])
        }
        return lines.isShortened ? lines.lines : []
    }

    /// Every line, a blank line apart, as Show All's sheet lists them; empty
    /// when the message says everything.
    var listText: String {
        AlertLines(self.list).whole
    }
}
