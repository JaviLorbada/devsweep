import os

/// The intervals Instruments' os_signpost instrument shows for the kit's
/// work, under the bundle id: a scan and its listings in the Scan category,
/// each item and folder it measures in Measure, each item cleaned in Clean.
/// While nothing records, each costs a few microseconds, and none changes
/// what the kit does or prints.
struct Signposts: Sendable {
    private let scanning = OSSignposter(subsystem: ProductInfo.bundleIdentifier, category: "Scan")
    private let measuring = OSSignposter(subsystem: ProductInfo.bundleIdentifier, category: "Measure")
    private let cleaning = OSSignposter(subsystem: ProductInfo.bundleIdentifier, category: "Clean")

    /// A whole scan, from its first item to its last listing.
    func scan(_ options: ScanOptions) -> Interval {
        let name: StaticString = "Scan"
        let state = self.scanning.beginInterval(
            name,
            id: self.scanning.makeSignpostID(),
            "items \(options.concurrentItems) at a time, folders \(options.concurrentFolders) at a time",
        )
        return Interval(name, on: self.scanning, state: state)
    }

    /// Listing installed Xcodes, simulator runtimes and the rest.
    func extras() -> Interval {
        let name: StaticString = "Extras"
        let state = self.scanning.beginInterval(name, id: self.scanning.makeSignpostID())
        return Interval(name, on: self.scanning, state: state)
    }

    /// Listing what Android Studio keeps.
    func android() -> Interval {
        let name: StaticString = "Android"
        let state = self.scanning.beginInterval(name, id: self.scanning.makeSignpostID())
        return Interval(name, on: self.scanning, state: state)
    }

    /// One item: finding its folders and measuring them.
    func item(_ item: Item) -> Interval {
        let name: StaticString = "Item"
        let state = self.measuring.beginInterval(
            name,
            id: self.measuring.makeSignpostID(),
            "\(item.rawValue, privacy: .public)",
        )
        return Interval(name, on: self.measuring, state: state)
    }

    /// One folder's walk. The unified log keeps its path private, as it
    /// does any string not marked public.
    func folder(_ path: String) -> Interval {
        let name: StaticString = "Folder"
        let state = self.measuring.beginInterval(name, id: self.measuring.makeSignpostID(), "\(path)")
        return Interval(name, on: self.measuring, state: state)
    }

    /// Cleaning one item, or some of its parts.
    func clean(_ item: Item, mode: CleanMode) -> Interval {
        let name: StaticString = "Item"
        let state = self.cleaning.beginInterval(
            name,
            id: self.cleaning.makeSignpostID(),
            "\(item.rawValue, privacy: .public), \(mode == .trash ? "trash" : "delete", privacy: .public)",
        )
        return Interval(name, on: self.cleaning, state: state)
    }

    /// An interval that has begun, for `end` to end once.
    struct Interval: Sendable {
        private let name: StaticString
        private let signposter: OSSignposter
        private let state: OSSignpostIntervalState

        fileprivate init(_ name: StaticString, on signposter: OSSignposter, state: OSSignpostIntervalState) {
            self.name = name
            self.signposter = signposter
            self.state = state
        }

        func end() {
            self.signposter.endInterval(self.name, self.state)
        }

        /// Ends it with the size measured.
        func end(kilobytes: Int64) {
            self.signposter.endInterval(self.name, self.state, "\(kilobytes) KB")
        }
    }
}
