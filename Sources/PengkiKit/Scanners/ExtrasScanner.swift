import Foundation

/// Installed Xcodes, simulator runtimes and, when the config asks, git
/// worktrees and every simulator. Listed, never deleted by a scan.
struct ExtrasScanner: ListingScanner {
    func scan(in context: ScanContext) async -> Extras {
        let interval = context.signposts.extras()
        defer {
            interval.end()
        }

        let now = context.clock.now()
        let deviceSets = context.config.includeSimulators
            ? await SimctlDeviceSets(simctl: context.tools.simctl)
            : SimctlDeviceSets()
        return await Extras(
            xcodes: self.xcodes(in: context),
            runtimes: self.runtimes(in: context, now: now, devices: deviceSets.lists[.default]),
            worktrees: context.config.includeWorktrees ? WorktreeScanner().scan(in: context) : [],
            simulators: deviceSets.simulators(now: now),
        )
    }

    // MARK: Xcodes

    func xcodes(in context: ScanContext) async -> [InstalledXcode] {
        var selected = await context.tools.xcodeSelect.selectedDeveloperDirectory()
        selected = selected.removingSuffix("/Contents/Developer")
        let selectedReal = selected.isEmpty ? nil : FileSystem.physicalDirectory(selected)

        var result: [InstalledXcode] = []
        for directory in context.config.applicationsDirectories where !directory.isEmpty {
            let folder = context.policy.expandTilde(directory)
            for name in context.files.globNames(folder) where FileSystem.matches(name, pattern: "Xcode*.app") {
                let app = "\(folder)/\(name)"
                guard context.files.isDirectory(app), !context.files.isSymlink(app) else {
                    continue
                }

                let isSelected = selectedReal
                    .map { FileSystem.physicalDirectory(app)?.bytesEqual($0) ?? false } ?? false
                result.append(InstalledXcode(
                    path: app,
                    version: PropertyList
                        .string(at: "\(app)/Contents/Info.plist", key: "CFBundleShortVersionString") ?? "?",
                    build: PropertyList.string(at: "\(app)/Contents/version.plist", key: "ProductBuildVersion") ?? "?",
                    kilobytes: context.measurer.measure(app).kilobytes,
                    lastOpened: context.tools.lastUsedDates.lastUsedDate(of: app),
                    isSelected: isSelected,
                ))
            }
        }
        return result
    }

    // MARK: Runtimes

    /// - Parameter devices: simctl's device list, when the scan already read
    ///   it; otherwise read once there are runtimes, as the script reads it.
    func runtimes(in context: ScanContext, now: Date, devices: SimctlDeviceList?) async -> [SimulatorRuntime] {
        let simctl = context.tools.simctl
        guard simctl.isAvailable, let runtimesData = await simctl.runtimesJSON(),
              !runtimesData.isEmpty
        else {
            return []
        }

        let list = SimctlRuntimeList(runtimesData)
        let devices = if let devices {
            devices
        } else {
            await SimctlDeviceList(simctl.devicesJSON(in: .default) ?? Data())
        }
        let downloads = self.downloads(list)
        return self.runtimes(list, devices: devices, now: now).map { runtime in
            guard let folder = downloads[runtime.id] else {
                return runtime
            }

            let kilobytes = context.measurer.measure(folder).kilobytes
            return kilobytes > 0 ? runtime.counting(downloadKilobytes: kilobytes) : runtime
        }
    }

    /// The download macOS keeps for each runtime that has one of its own, by
    /// runtime id: the MobileAsset folder simctl's `parentImagePath` is in,
    /// which `simctl runtime delete` removes with the runtime. simctl's size
    /// leaves it out. Not counted, as the bash script decides: a folder that
    /// holds any runtime's own files, this one's included, which `sizeBytes`
    /// already counts, and one several runtimes name, which removing one of
    /// them doesn't free.
    func downloads(_ list: SimctlRuntimeList) -> [String: String] {
        var parents: [String: String] = [:]
        for (id, runtime) in list.runtimes {
            parents[id] = runtime.parentImagePath.flatMap(self.assetFolder)
        }
        let namedBy = Dictionary(grouping: parents.values) { $0 }.mapValues(\.count)
        let paths = list.runtimes.map { $0.runtime.path ?? "" }
        return parents.filter { _, folder in
            let inside = Array((folder + "/").utf8)
            return namedBy[folder] == 1
                && !paths.contains { $0.utf8.elementsEqual(folder.utf8) || $0.utf8.starts(with: inside) }
        }
    }

    /// The `.asset` folder a path is in, as the script's `/^(.*\.asset)(\/|$)/`
    /// finds it: up to the last `.asset` that ends the path or a folder's
    /// name, on the path's first line. Nil when there is none.
    func assetFolder(_ path: String) -> String? {
        let bytes = Array(path.utf8)
        let marker = Array(".asset".utf8)
        // JavaScript's `.` stops at a line break: \n, \r, U+2028 or U+2029.
        let lineEnd = bytes.indices.first { index in
            bytes[index] == 0x0A || bytes[index] == 0x0D
                || (bytes[index...].starts(with: [0xE2, 0x80]) && index + 2 < bytes.count
                    && (bytes[index + 2] == 0xA8 || bytes[index + 2] == 0xA9))
        } ?? bytes.count
        let ends = (0..<max(0, lineEnd - marker.count + 1)).map { $0 + marker.count }.filter { end in
            bytes[(end - marker.count)..<end].elementsEqual(marker) && (end == bytes.count || bytes[end] == 0x2F)
        }
        return ends.last.map { String(decoding: bytes[..<$0], as: UTF8.self) }
    }

    /// Joins `simctl runtime list -j` with `simctl list devices -j`, sorted by
    /// platform, then newest version first.
    func runtimes(_ list: SimctlRuntimeList, devices: SimctlDeviceList, now: Date) -> [SimulatorRuntime] {
        let parsed = list.runtimes.map { id, runtime in
            let identifier = runtime.runtimeIdentifier ?? ""
            return SimulatorRuntime(
                id: id,
                identifier: identifier,
                platform: RuntimeIdentifier(identifier).platform,
                version: runtime.version ?? "?",
                build: runtime.build ?? "?",
                kilobytes: runtime.kilobytes,
                lastUsedDay: runtime.lastUsedDay,
                daysSinceUsed: runtime.daysSinceUsed(now: now),
                simulatorCount: devices.count(for: identifier),
            )
        }
        // A stable sort, like JavaScript's.
        return parsed.enumerated()
            .sorted { a, b in
                let platform = a.element.platform.caseInsensitiveCompare(b.element.platform)
                if platform != .orderedSame {
                    return platform == .orderedAscending
                }
                let version = b.element.version.compare(a.element.version, options: .numeric)
                if version != .orderedSame {
                    return version == .orderedAscending
                }
                return a.offset < b.offset
            }
            .map(\.element)
    }
}
