// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .strictMemorySafety(),
]

let package = Package(
    name: "pengki",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "PengkiKit", targets: ["PengkiKit"]),
        .executable(name: "devsweep", targets: ["devsweep"]),
        .executable(name: "PengkiApp", targets: ["PengkiApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.6.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1"),
    ],
    targets: [
        .target(name: "PengkiKit", swiftSettings: swiftSettings),
        .executableTarget(
            name: "devsweep",
            dependencies: [
                "PengkiKit",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "PengkiApp",
            dependencies: [
                "PengkiKit",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PengkiKitTests",
            dependencies: ["PengkiKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PengkiAppTests",
            dependencies: ["PengkiApp", "PengkiKit"],
            swiftSettings: swiftSettings
        ),
    ]
)
