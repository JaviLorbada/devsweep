/// Old Homebrew versions and downloads. Brew measures and deletes them itself.
public struct HomebrewScanner: Scanner {
    public let item = Item.homebrew

    public func location(in context: ScanContext) async -> String {
        context.tools.brew.isAvailable ? "brew cleanup --prune=all" : "Homebrew not installed"
    }

    public func collect(in context: ScanContext) async -> [String] {
        []
    }

    public func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        guard context.tools.brew.isAvailable else {
            progress(0)
            return await ItemResult(item: self.item, paths: [], kilobytes: 0, location: self.location(in: context))
        }
        guard let output = await dryRun(context.tools.brew, within: context.config.homebrewTimeLimit) else {
            progress(0)
            return ItemResult(
                item: self.item,
                paths: [],
                kilobytes: 0,
                location: "brew cleanup --prune=all took too long to answer",
                sizeKnown: false,
            )
        }

        let kilobytes = Self.kilobytes(fromDryRun: output)
        progress(kilobytes * 1024)
        return await ItemResult(item: self.item, paths: [], kilobytes: kilobytes, location: self.location(in: context))
    }

    /// What the dry run prints, or nil when `limit` passes first: then brew
    /// is stopped, with everything it started.
    private func dryRun(_ brew: any BrewClient, within limit: Duration?) async -> String? {
        guard let limit else {
            return await brew.cleanupDryRun()
        }

        return await withTaskGroup(of: String?.self) { group in
            group.addTask {
                await brew.cleanupDryRun()
            }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            let first = await group.next()
            group.cancelAll()
            return first.flatMap(\.self)
        }
    }

    /// Size in KB from the dry run's "would free approximately 1.5GB" line.
    /// The last such line wins. Homebrew counts in thousands: its 1.5GB is
    /// 1.5 billion bytes, rounded to the nearest 1024-byte KB.
    static func kilobytes(fromDryRun output: String) -> Int64 {
        var result: Double = 0
        for line in output.split(separator: "\n", omittingEmptySubsequences: false)
            where line.contains("would free approximately")
        {
            let fields = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            var value = ""
            for (index, field) in fields.enumerated() where field == "approximately" {
                value = index + 1 < fields.count ? String(fields[index + 1]) : ""
            }
            let unit = String(value.drop(while: { $0.isASCII && ($0.isNumber || $0 == ".") }))
            let bytes: Double = switch unit {
            case "B":
                1
            case "KB":
                1e3
            case "MB":
                1e6
            case "GB":
                1e9
            case "TB":
                1e12
            default:
                0
            }
            result = leadingNumber(value) * bytes / 1024
        }
        // awk's printf "%d" of kb + 0.5: rounded, halves up.
        let rounded = result + 0.5
        guard rounded.isFinite, rounded >= 1, rounded < Double(Int64.max) else {
            return 0
        }

        return Int64(rounded)
    }

    /// The number at the start of `text`, like awk's `text + 0`.
    static func leadingNumber(_ text: String) -> Double {
        var scalars = Substring(text).unicodeScalars.drop(while: { $0 == " " || $0 == "\t" })
        var negative = false
        if let sign = scalars.first, sign == "+" || sign == "-" {
            negative = sign == "-"
            scalars = scalars.dropFirst()
        }
        let whole = String(String.UnicodeScalarView(scalars.prefix(while: { ("0"..."9").contains($0) })))
        scalars = scalars.dropFirst(whole.unicodeScalars.count)
        var fraction = ""
        if scalars.first == "." {
            fraction = String(String.UnicodeScalarView(scalars.dropFirst().prefix(while: { ("0"..."9").contains($0) })))
        }
        guard !whole.isEmpty || !fraction.isEmpty else {
            return 0
        }

        let value = Double("\(whole.isEmpty ? "0" : whole).\(fraction.isEmpty ? "0" : fraction)") ?? 0
        return negative ? -value : value
    }
}
