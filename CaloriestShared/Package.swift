// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CaloriestShared",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "CaloriestShared",
            targets: ["CaloriestShared"]
        )
    ],
    targets: [
        .target(
            name: "CaloriestShared",
            path: "Sources/CaloriestShared"
        )
    ]
)
