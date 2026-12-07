import DevSweepKit

/// The words the Simulators screen uses for each simulator.
extension Simulator {
    /// "runtime gone" for a simulator that can't run, "98 days unused" for
    /// one flagged after `staleDays`, nil for the others.
    func badge(staleDays: Int) -> String? {
        guard self.isAvailable else {
            return "runtime gone"
        }
        guard self.flagReason(staleDays: staleDays) != nil, let days = self.daysSinceUsed else {
            return nil
        }

        return days == 1 ? "1 day unused" : "\(days) days unused"
    }

    /// "iOS 27.1", and "iOS 27.1, for previews" for one Xcode made on its own.
    var detail: String {
        switch self.deviceSet {
        case .default:
            self.runtime
        case .previews:
            "\(self.runtime), for previews"
        case .testing:
            "\(self.runtime), for tests"
        }
    }

    /// When it was last used.
    var usage: String {
        guard let day = self.lastUsedDay else {
            return "Never used."
        }

        switch self.daysSinceUsed {
        case let days? where days == 1:
            return "Last used on \(day), 1 day ago."
        case let days? where days > 1:
            return "Last used on \(day), \(days) days ago."
        default:
            return "Last used on \(day)."
        }
    }

    /// "used 2026-07-08", or "never used".
    var lastUse: String {
        self.lastUsedDay.map { "used \($0)" } ?? "never used"
    }

    /// What VoiceOver reads for its row: its name, its size and its badge.
    func accessibilityLabel(staleDays: Int) -> String {
        let named = "\(self.name), \(SizeText.of(kilobytes: self.kilobytes))"
        return self.badge(staleDays: staleDays).map { "\(named), \($0)" } ?? named
    }

    /// The inspector's heading over the last use: why it's flagged, when it is.
    func usageHeading(staleDays: Int) -> String {
        self.flagReason(staleDays: staleDays) == nil ? "Usage" : "Why it is flagged"
    }

    /// "runtime gone" for one that can't run, "looks unused" for a flagged
    /// one, otherwise simctl's state in words: "booted", "shut down".
    func status(staleDays: Int) -> String {
        if !self.isAvailable {
            return "runtime gone"
        }
        if self.flagReason(staleDays: staleDays) != nil {
            return "looks unused"
        }
        return self.isShutdown ? "shut down" : self.state.lowercased()
    }

    /// What its size is.
    var sizeExplanation: String {
        "Its data, as simctl measures it: the apps installed on it and what they keep."
    }
}

/// The words the Simulators inspector uses for each device set.
extension Simulator.DeviceSet {
    /// What the inspector calls a simulator in this set.
    var kind: String {
        switch self {
        case .default:
            "Simulator"
        case .previews:
            "Previews simulator"
        case .testing:
            "Test clone"
        }
    }

    /// Where a simulator in this set comes from.
    var origin: String {
        switch self {
        case .default:
            "One of the simulators Xcode and Simulator show."
        case .previews:
            "Xcode made it to show SwiftUI previews, and makes another when a preview needs one."
        case .testing:
            "Xcode cloned it to run tests in parallel, and clones another when tests need one."
        }
    }

    /// What happens to a simulator in this set whose runtime is gone. The
    /// Overview's Simulators item cleans only the default set.
    var whatHappensWithoutRuntime: String {
        let gone = "Its runtime is gone, so it can't run."
        return switch self {
        case .default:
            "\(gone) The Overview's Simulators item removes it, with xcrun simctl delete unavailable."
        case .previews,
             .testing:
            "\(gone) You can delete it here. The Overview cleans only the default device set."
        }
    }
}

/// The words the inspector's buttons and their sheets use for each action.
/// Erasing uses Simulator's and Xcode's own name for it.
extension Simulator.Action {
    /// The inspector's button.
    var title: String {
        switch self {
        case .delete:
            "Delete Simulator"
        case .erase:
            "Erase All Content and Settings"
        }
    }

    /// The sheet's button, short where the title is long.
    var confirmation: String {
        switch self {
        case .delete:
            "Delete Simulator"
        case .erase:
            "Erase"
        }
    }

    /// "Erase all content and settings on iPhone 17?"
    func question(_ simulator: Simulator) -> String {
        switch self {
        case .delete:
            "Delete \(simulator.name)?"
        case .erase:
            "Erase all content and settings on \(simulator.name)?"
        }
    }

    /// What goes, and what stays.
    var warning: String {
        switch self {
        case .delete:
            "This permanently deletes the simulator and all its apps and data. Nothing goes to the Trash."
        case .erase:
            "Its apps, their data and its settings go, as if it were new. "
                + "The simulator itself stays. This can't be undone."
        }
    }

    /// What the sheet says while simctl works.
    var progress: String {
        switch self {
        case .delete:
            "Deleting…"
        case .erase:
            "Erasing…"
        }
    }

    /// What the sheet says when simctl fails.
    var failure: String {
        "Couldn’t \(self.rawValue) this simulator. Scan again to check its current state."
    }
}
