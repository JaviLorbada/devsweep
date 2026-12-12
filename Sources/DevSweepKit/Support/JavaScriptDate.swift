import Foundation

/// A date in one of the ISO 8601 forms JavaScript's `Date.parse` reads.
/// Date-time forms without an offset are local time; date-only forms are UTC.
struct JavaScriptDate {
    /// Since 1970, as `Date.parse` returns it.
    let milliseconds: Double

    /// Nil for text in any other form.
    init?(_ text: String) {
        // swiftlint:disable:next line_length
        let pattern = #/^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2})(?::(\d{2})(?:\.(\d{1,9}))?)?(Z|[+-]\d{2}:\d{2})?)?$/#
        guard let match = text.wholeMatch(of: pattern) else {
            return nil
        }

        var parts = DateComponents()
        parts.year = Int(match.1)
        parts.month = Int(match.2)
        parts.day = Int(match.3)
        parts.hour = match.4.flatMap { Int($0) } ?? 0
        parts.minute = match.5.flatMap { Int($0) } ?? 0
        parts.second = match.6.flatMap { Int($0) } ?? 0

        var calendar = Calendar(identifier: .gregorian)
        if match.4 == nil {
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        } else if let zone = match.8 {
            if zone == "Z" {
                calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            } else {
                let sign = zone.hasPrefix("-") ? -1 : 1
                let hours = Int(zone.dropFirst().prefix(2)) ?? 0
                let minutes = Int(zone.suffix(2)) ?? 0
                guard let offset = TimeZone(secondsFromGMT: sign * (hours * 3600 + minutes * 60)) else {
                    return nil
                }

                calendar.timeZone = offset
            }
        } else {
            calendar.timeZone = .current
        }
        guard let date = calendar.date(from: parts) else {
            return nil
        }

        var milliseconds = (date.timeIntervalSince1970 * 1000).rounded()
        if let fraction = match.7 {
            milliseconds += Double(String(fraction.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0)) ?? 0
        }
        self.milliseconds = milliseconds
    }
}
