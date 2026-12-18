import Foundation
import PengkiKit

/// What the window says after a clean, or a put back, that left something
/// alone. However much that is, the alert stays a few lines long, so it fits
/// the screen; the whole list waits behind Show All.
struct CleanNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    /// Every line, when the message has only the first few or sums them up;
    /// empty when it says everything.
    let list: [String]

    init(title: String, message: String, list: [String] = []) {
        self.title = title
        self.message = message
        self.list = list
    }

    /// Xcode or Simulator didn't quit when asked, so nothing was cleaned.
    static func notQuit(_ apps: [DeveloperApp]) -> CleanNotice {
        CleanNotice(
            title: "\(apps.map(\.rawValue).joined(separator: " and ")) didn't quit",
            message: "Nothing was cleaned. Quit them yourself, for example after saving your work, and clean again.",
        )
    }

    /// Xcode or Simulator opened after the question, so nothing was cleaned.
    static func appsOpen(_ running: Set<DeveloperApp>) -> CleanNotice {
        CleanNotice(title: "Nothing was cleaned", message: StatusText.runningApps(running))
    }

    /// A scan, or another clean, took the rows between the question and the
    /// answer, so nothing was cleaned: said, not silently dropped.
    static var rowsTaken: CleanNotice {
        CleanNotice(
            title: "Nothing was cleaned",
            message: "A scan started before you answered. Clean again once it's done.",
        )
    }

    /// What a clean left alone; nil when it left nothing. A few lines show
    /// as they are; more show a line an item, and the list has them all.
    static func leftAlone(_ items: [LeftAlone]) -> CleanNotice? {
        let lines = items.flatMap(\.lines)
        guard !lines.isEmpty else {
            return nil
        }

        let title = "Some things were left alone"
        guard lines.count > Self.fewLines else {
            return CleanNotice(title: title, message: lines.joined(separator: "\n"))
        }

        let summaries = items.filter { !$0.lines.isEmpty }.map(\.summary)
        return CleanNotice(title: title, message: Self.firstFew(summaries), list: lines)
    }

    /// The folders a put back couldn't move back; nil when there are none.
    static func notPutBack(_ folders: [String]) -> CleanNotice? {
        guard !folders.isEmpty else {
            return nil
        }

        return CleanNotice(
            title: "Some folders couldn't be put back",
            message: "Something now stands where they were, or the folder that held them changed. They are still "
                + "in the Trash:\n"
                + self.firstFew(folders),
            list: folders.count > self.fewLines ? folders : [],
        )
    }

    /// How many lines an alert shows before it shortens them.
    private static let fewLines = 4

    /// `lines` a line each, or the first few of them and how many more.
    private static func firstFew(_ lines: [String]) -> String {
        guard lines.count > self.fewLines else {
            return lines.joined(separator: "\n")
        }

        let shown = lines.prefix(Self.fewLines - 1)
        return (shown + ["And \(lines.count - shown.count) more."]).joined(separator: "\n")
    }
}
