import DevSweepKit
import Foundation
@testable import DevSweepApp

/// Extras like the ones on a machine with Xcode 27.2, a renamed older Xcode
/// with a long name, and runtimes in every state.
let sampleExtras = Extras(
    xcodes: [
        InstalledXcode(
            path: "/Applications/Xcode.app",
            version: "27.2",
            build: "27B48",
            kilobytes: 12_582_912,
            lastOpened: Date(timeIntervalSince1970: 1_792_000_000),
            isSelected: true,
        ),
        InstalledXcode(
            path: "/Applications/Xcode-26.4.1-Release-Candidate-For-Testing.app",
            version: "26.4.1",
            build: "17E5170d",
            kilobytes: 11_534_336,
            lastOpened: nil,
            isSelected: false,
        ),
    ],
    runtimes: [
        SimulatorRuntime(
            id: "3AE7A17A-16F5-4C66-93F3-64D01113741A",
            identifier: "com.apple.CoreSimulator.SimRuntime.iOS-27-1",
            platform: "iOS",
            version: "27.1",
            build: "24A94401",
            kilobytes: 7_689_179,
            lastUsedDay: "2026-10-21",
            daysSinceUsed: 0,
            simulatorCount: 4,
        ),
        SimulatorRuntime(
            id: "A058C5C7-2E8A-4B00-9AF5-F0959DFA9C92",
            identifier: "com.apple.CoreSimulator.SimRuntime.iOS-18-5",
            platform: "iOS",
            version: "18.5",
            build: "22F77",
            kilobytes: 8_295_197,
            lastUsedDay: "2026-03-01",
            daysSinceUsed: 235,
            simulatorCount: 0,
        ),
        SimulatorRuntime(
            id: "9E8D7C6B-0000-4000-8000-000000000003",
            identifier: "com.apple.CoreSimulator.SimRuntime.watchOS-26-1",
            platform: "watchOS",
            version: "26.1",
            build: "23R61",
            kilobytes: 4_089_446,
            lastUsedDay: nil,
            daysSinceUsed: nil,
            simulatorCount: 1,
        ),
    ],
    worktrees: sampleWorktrees,
    simulators: sampleSimulators,
)

/// Simulators as the scan lists them, the largest first: booted, unused for
/// weeks or months, never used, one whose runtime is gone, and two Xcode
/// made on its own.
let sampleSimulators = [
    sampleSimulator("iPhone 18 Pro Max", runtime: "iOS 27.1", state: "Booted", kilobytes: 10_081_016, daysAgo: 1),
    sampleSimulator("iPhone 16 Pro", runtime: "iOS 26.5", kilobytes: 7_011_000, daysAgo: 54),
    sampleSimulator("iPhone Air", runtime: "iOS 26.5", kilobytes: 6_281_372, daysAgo: 98),
    sampleSimulator("iPhone 17 Pro", kilobytes: 2_097_152, daysAgo: 30, set: .previews),
    sampleSimulator("Clone 1 of iPhone 17 Pro Max", kilobytes: 1_048_576, daysAgo: 2, set: .testing),
    sampleSimulator("iPad Pro 13-inch (M5)", kilobytes: 18020, daysAgo: nil),
    sampleSimulator("iPhone 17", runtime: "iOS 26.2", kilobytes: 8192, daysAgo: 200, available: false),
]

func sampleSimulator(
    _ name: String,
    runtime: String = "iOS 27.1",
    state: String = "Shutdown",
    kilobytes: Int64,
    daysAgo: Int?,
    set: Simulator.DeviceSet = .default,
    available: Bool = true,
) -> Simulator {
    Simulator(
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

/// Worktrees in each state: kept for changes, with nothing to lose, with
/// commits on no branch, and locked, with long names.
let sampleWorktrees = [
    sampleWorktree("portfolio-copy-typography-ec440f", changes: 15),
    sampleWorktree("readme-credits-readability-9b0801", branch: nil),
    sampleWorktree("marble-game-exploration-2c9287"),
    sampleWorktree("theme-pr-review-testing-e2049e", branch: nil, commitsKept: false),
    sampleWorktree("sync-integration-review-workflow-264975", locked: true),
]

func sampleWorktree(
    _ name: String,
    branch: String? = "javi/feature-with-a-long-branch-name",
    changes: Int = 0,
    commitsKept: Bool = true,
    locked: Bool = false,
) -> GitWorktree {
    GitWorktree(
        path: "/Users/someone/Documents/Workspace/portfolio/.tool/worktrees/\(name)",
        repository: "/Users/someone/Documents/Workspace/portfolio",
        branch: branch,
        kilobytes: 623_000,
        lastCommit: Date(timeIntervalSince1970: 1_792_000_000),
        changes: changes,
        commitsKept: commitsKept,
        isLocked: locked,
    )
}

/// Results with every item measured, long labels and a full DerivedData breakdown.
let sampleResults: [ItemResult] = Item.allCases.enumerated().map { index, item in
    let breakdown = item == .derivedData
        ? DerivedDataBreakdown(
            compilationCacheKilobytes: 43_000_000,
            moduleCacheKilobytes: 4_300_000,
            otherKilobytes: 6_000_000,
            projects: (1...8).map { n in
                DerivedDataProject(
                    name: "AVeryLongFolderName-\(n)/AnEvenLongerProjectName",
                    status: n == 3 ? .gone : .built("2026-10-2\(n % 10)"),
                    kilobytes: Int64(47_000_000 / n),
                    folder: "/dd/P\(n)",
                    workspacePath: "/w/P\(n)",
                )
            },
        )
        : nil
    return ItemResult(
        item: item,
        paths: (0..<(index + 1))
            .map { "/Users/someone/Library/Somewhere/Deep/Inside/A/Long/Path/\(item.rawValue)-\($0)" },
        kilobytes: Int64(200_000_000 / (index + 1)),
        location: "~/Library/Containers/com.apple.CoreDevice.CoreDeviceService/Data/Library/Caches/\(item.rawValue)",
        derivedData: breakdown,
    )
}

/// Android Studio with long names in every list, an emulator unused since 2025.
let sampleAndroid = AndroidReport(
    studios: [AndroidEntry(
        kind: .studio,
        path: "/Applications/Android Studio Preview With A Long Name.app",
        title: "Android Studio Preview With A Long Name 2025.3",
        detail: "AI-253.1",
        kilobytes: 3_500_000,
    )],
    sdk: "/Users/someone/Library/Android/sdk",
    systemImages: [AndroidEntry(
        kind: .systemImage,
        path: "/Users/someone/Library/Android/sdk/system-images/android-36/google_apis_playstore/arm64-v8a",
        title: "API 36, Google Play Store with a long tag",
        detail: "arm64-v8a",
        kilobytes: 9_000_000,
        lastUsed: Date(timeIntervalSince1970: 1_740_000_000),
        emulatorCount: 0,
    )],
    platforms: [AndroidEntry(
        kind: .platform,
        path: "/Users/someone/Library/Android/sdk/platforms/android-36",
        title: "Android 16 (API 36)",
        detail: "android-36",
        kilobytes: 120_000,
    )],
    buildTools: [AndroidEntry(
        kind: .buildTools,
        path: "/Users/someone/Library/Android/sdk/build-tools/36.0.0",
        title: "Build tools 36.0.0",
        kilobytes: 150_000,
    )],
    otherSDKParts: [AndroidEntry(
        kind: .sdkPart,
        path: "/Users/someone/Library/Android/sdk/emulator",
        title: "Emulator",
        detail: "emulator",
        kilobytes: 900_000,
    )],
    emulators: [AndroidEntry(
        kind: .emulator,
        path: "/Users/someone/.android/avd/Pixel_10_Pro_With_A_Long_Name.avd",
        title: "Pixel 10 Pro With A Long Name",
        detail: "API 36, Google Play",
        kilobytes: 6_000_000,
        lastUsed: Date(timeIntervalSince1970: 1_740_000_000),
    )],
    gradleCaches: [AndroidEntry(
        kind: .gradleCache,
        path: "/Users/someone/.gradle/caches",
        title: "Dependency and build caches",
        detail: "caches",
        kilobytes: 4_000_000,
    )],
)

/// A measured result for `item`, in one folder.
func result(_ item: Item, kilobytes: Int64) -> ItemResult {
    ItemResult(item: item, paths: ["/Users/someone/\(item.rawValue)"], kilobytes: kilobytes, location: "")
}

extension Tally {
    /// `results` as rows, every one measured, in that order.
    static func measured(_ results: [ItemResult]) -> Tally {
        Tally(order: results.map(\.item), rows: measuredRows(results))
    }
}

/// `results` as rows, every one measured.
func measuredRows(_ results: [ItemResult]) -> [Item: ScanRow] {
    Dictionary(
        uniqueKeysWithValues: results
            .map { ($0.item, ScanRow(item: $0.item, state: .measured, result: $0)) },
    )
}
