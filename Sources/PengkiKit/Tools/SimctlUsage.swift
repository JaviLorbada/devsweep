import Foundation

/// What simctl says of a runtime's or a simulator's size and last use, read
/// as the bash script reads it.
protocol SimctlUsage {
    /// Its size in bytes, nil when simctl leaves it out.
    var sizeBytes: Double? { get }
    /// When it was last used, nil when never.
    var lastUsedAt: String? { get }
}

extension SimctlUsage {
    /// The size in kilobytes, rounded half up, as the script rounds it.
    var kilobytes: Int64 {
        Int64(((self.sizeBytes ?? 0) / 1024 + 0.5).rounded(.down))
    }

    /// The day it was last used, `YYYY-MM-DD`; nil when never.
    var lastUsedDay: String? {
        self.lastUsedAt.flatMap { $0.isEmpty ? nil : String($0.prefix(10)) }
    }

    /// Whole days from its last use to `now`; nil when never or the date
    /// doesn't parse.
    func daysSinceUsed(now: Date) -> Int? {
        self.lastUsedAt.flatMap(JavaScriptDate.init).map {
            Int(((now.timeIntervalSince1970 * 1000 - $0.milliseconds) / 86_400_000).rounded(.down))
        }
    }
}
