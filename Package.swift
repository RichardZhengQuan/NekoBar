// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "NekoBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "NekoBar", targets: ["NekoBar"])
    ],
    targets: [
        .executableTarget(
            name: "NekoBar",
            path: "Sources/NekoBar",
            exclude: ["Resources"]
        ),
        .testTarget(
            name: "NekoBarTests",
            path: "Tests/NekoBarTests"
        )
    ]
)
