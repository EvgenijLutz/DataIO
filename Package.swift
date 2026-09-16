// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription


let package = Package(
    name: "DataIO",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .tvOS(.v15),
        .watchOS(.v9),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "DataIO",
            targets: ["DataIO"]
        ),
    ],
    targets: [
        .target(
            name: "DataIO"
        ),
        .testTarget(
            name: "DataIOTests",
            dependencies: ["DataIO"]
        ),
    ]
)
