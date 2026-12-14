// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .strictMemorySafety(),
]

let package = Package(
    name: "devsweep",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "DevSweepKit", targets: ["DevSweepKit"]),
        .executable(name: "devsweep", targets: ["devsweep"]),
        .executable(name: "DevSweepApp", targets: ["DevSweepApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.6.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1"),
    ],
    targets: [
        .target(name: "DevSweepKit", swiftSettings: swiftSettings),
        .executableTarget(
            name: "devsweep",
            dependencies: [
                "DevSweepKit",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "DevSweepApp",
            dependencies: [
                "DevSweepKit",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "DevSweepKitTests",
            dependencies: ["DevSweepKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "DevSweepAppTests",
            dependencies: ["DevSweepApp", "DevSweepKit"],
            swiftSettings: swiftSettings
        ),
    ]
)
