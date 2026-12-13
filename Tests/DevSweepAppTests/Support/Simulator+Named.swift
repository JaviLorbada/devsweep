import DevSweepKit
import Foundation

extension Simulator {
    /// A simulator as the scan lists it, last used `daysAgo` days before the
    /// sample data's today, or never.
    init(
        named name: String,
        runtime: String = "iOS 27.1",
        state: String = "Shutdown",
        kilobytes: Int64,
        daysAgo: Int?,
        set: DeviceSet = .default,
        available: Bool = true,
    ) {
        self.init(
            id: "UDID-\(name)",
            name: name,
            runtime: runtime,
            state: state,
            kilobytes: kilobytes,
            lastUsedDay: daysAgo.map { DayFormat.utc(Date(timeIntervalSince1970: 1_792_000_000 - Double($0) * 86400)) },
            daysSinceUsed: daysAgo,
            deviceSet: set,
            isAvailable: available,
        )
    }
}
