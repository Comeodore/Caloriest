// swift-tools-version: 6.2
import PackageDescription

let appConcurrency: [SwiftSetting] = [
    .swiftLanguageMode(.v5),
    .enableExperimentalFeature("StrictConcurrency"),
    .enableUpcomingFeature("InferSendableFromCaptures"),
    .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
    .enableUpcomingFeature("DisableOutwardActorInference"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("MemberImportVisibility")
]

let package = Package(
    name: "CaloriestStore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CaloriestStore", targets: ["CaloriestStore"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.1")
    ],
    targets: [
        .target(
            name: "CaloriestStore",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: appConcurrency + [.defaultIsolation(MainActor.self)]
        ),
        .executableTarget(
            name: "CrashWriter",
            dependencies: ["CaloriestStore"],
            swiftSettings: appConcurrency
        ),
        .testTarget(
            name: "CaloriestStoreTests",
            dependencies: ["CaloriestStore", "CrashWriter", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: appConcurrency
        )
    ]
)
