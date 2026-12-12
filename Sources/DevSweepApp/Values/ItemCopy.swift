import DevSweepKit
import Foundation

/// The words the window uses for each item.
extension Item {
    /// Short enough for "Clean ..." buttons, the scan capsule and treemap cells.
    var shortName: String {
        switch self {
        case .derivedData:
            "DerivedData"
        case .compilationCache:
            "Compilation cache"
        case .sourcePackages:
            "Package checkouts"
        case .simulators:
            "Simulators"
        case .deviceInstalls:
            "Device install cache"
        case .deviceSupport:
            "Device Support"
        case .swiftpmCache:
            "SwiftPM cache"
        case .swiftpmBuilds:
            ".build folders"
        case .xcodeBuilds:
            "Xcode build folders"
        case .gradleBuilds:
            "Gradle build folders"
        case .cocoapodsPods:
            "Pods folders"
        case .cargoBuilds:
            "Cargo target folders"
        case .nodeModules:
            "node_modules folders"
        case .npmCache:
            "npm cache"
        case .homebrew:
            "Homebrew"
        case .toolCaches:
            "Tool caches"
        }
    }

    /// What cleaning it does, for the inspector.
    var whatHappens: String {
        switch self {
        case .derivedData:
            "Build products, indexes and the shared compilation and module caches. Xcode rebuilds them on the next "
                + "build, so the first build after cleaning is slower."
        case .compilationCache:
            "Compilation results that Xcode builds share across checkouts, outside DerivedData. Builds fill "
                + "it again, so the first build after cleaning is slower."
        case .sourcePackages:
            "Package checkouts and artifacts that Xcode builds share. The next package resolve downloads what it "
                + "needs again."
        case .swiftpmCache:
            "Shared clones of every package you have resolved. The next package resolve downloads what it needs again."
        case .deviceSupport:
            "Debug symbols for OS versions your devices no longer run. The newest version per device model stays; "
                + "Xcode copies symbols again when a device connects."
        case .simulators:
            "Simulator devices whose iOS version is no longer installed, so they cannot boot. Removed through "
                + "simctl, never with rm, so they can't be put back."
        case .swiftpmBuilds:
            "Build output of local packages. Folders tracked in git are skipped. Comes back on the next swift build."
        case .homebrew:
            "Outdated formula versions and the download cache. Homebrew measures and removes these itself, so they "
                + "can't be put back."
        case .xcodeBuilds:
            "Output xcodebuild left next to a project. Only folders holding real Xcode output count; other folders "
                + "called build are left alone."
        case .npmCache:
            "Downloaded packages and npx runs. npm fetches again on the next install."
        case .deviceInstalls:
            "Cached app installs for physical devices. Rebuilt on the next install to a device."
        case .toolCaches:
            "Download caches of CocoaPods, Carthage, Sourcery, Playwright and JetBrains Toolbox. Each tool downloads "
                + "again when needed."
        case .gradleBuilds:
            "Build output next to a Gradle file. Gradle rebuilds it on the next build."
        case .cocoapodsPods:
            "Libraries CocoaPods installed for an Xcode project. Folders tracked in git are skipped. Run pod "
                + "install to get them back from the Podfile.lock; the project doesn't build until then."
        case .cargoBuilds:
            "Build output of Rust projects. Folders tracked in git are skipped. Comes back on the next cargo build, "
                + "which compiles every dependency again."
        case .nodeModules:
            "Packages installed for a JavaScript project. Folders tracked in git are skipped. Run npm install, or "
                + "yarn or pnpm, to get them back; the project doesn't run until then."
        }
    }

    /// Items whose own tool deletes them, so the Trash can't hold them.
    var cleanedByItsTool: Bool {
        self == .simulators || self == .homebrew
    }

    /// Whether the inspector lists its folders to tick one by one, as it
    /// does DerivedData's parts.
    var cleansByFolder: Bool {
        switch self {
        case .compilationCache,
             .sourcePackages,
             .swiftpmBuilds,
             .xcodeBuilds,
             .gradleBuilds,
             .cocoapodsPods,
             .cargoBuilds,
             .nodeModules:
            true
        default:
            false
        }
    }

    /// Whether a scan's defaults may tick it. Other languages' build folders
    /// never start ticked: each project needs its install or build again
    /// before it runs, so cleaning them is a choice to make.
    var canStartTicked: Bool {
        switch self {
        case .cocoapodsPods,
             .cargoBuilds,
             .nodeModules:
            false
        default:
            true
        }
    }

    /// Whether Xcode builds into it, so cleaning part of it while Xcode is
    /// open asks first: Xcode may have that project open.
    var xcodeBuildsInto: Bool {
        self == .derivedData || self == .xcodeBuilds
    }
}

extension SizeText {
    /// A disk's capacity, in whole gigabytes once it is that big: "995 GB".
    static func wholeGigabytes(kilobytes: Int64) -> String {
        let bytes = kilobytes * 1024
        return bytes >= 999_500_000 ? "\((bytes + 500_000_000) / 1_000_000_000) GB" : self.of(bytes: bytes)
    }
}
