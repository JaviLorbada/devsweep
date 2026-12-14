import Foundation

/// `simctl list devices -j` for each device set: the simulators Xcode and
/// Simulator show, and the ones Xcode makes for previews and tests.
struct SimctlDeviceSets: Sendable {
    let lists: [Simulator.DeviceSet: SimctlDeviceList]

    init(_ lists: [Simulator.DeviceSet: SimctlDeviceList] = [:]) {
        self.lists = lists
    }

    /// Each set's list, read once: the runtimes count their simulators in
    /// the default set's. None when simctl isn't there.
    init(simctl: any SimctlClient) async {
        guard simctl.isAvailable else {
            self.init()
            return
        }

        var lists: [Simulator.DeviceSet: SimctlDeviceList] = [:]
        for set in Simulator.DeviceSet.allCases {
            lists[set] = await SimctlDeviceList(simctl.devicesJSON(in: set) ?? Data())
        }
        self.init(lists)
    }

    /// Every simulator with a UDID, the largest first.
    func simulators(now: Date) -> [Simulator] {
        let simulators = Simulator.DeviceSet.allCases.flatMap { set in
            (self.lists[set]?.devices ?? []).compactMap { identifier, device -> Simulator? in
                guard let udid = device.udid else {
                    return nil
                }

                return Simulator(
                    id: udid,
                    name: device.name ?? "?",
                    runtime: RuntimeIdentifier(identifier).name,
                    state: device.state ?? "?",
                    kilobytes: device.kilobytes,
                    lastUsedDay: device.lastUsedDay,
                    daysSinceUsed: device.daysSinceUsed(now: now),
                    deviceSet: set,
                    isAvailable: device.isAvailable ?? true,
                )
            }
        }
        return simulators.sorted { a, b in
            if a.kilobytes != b.kilobytes {
                return a.kilobytes > b.kilobytes
            }
            if a.name != b.name {
                return a.name < b.name
            }
            return a.id < b.id
        }
    }
}
