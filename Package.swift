// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "PaperLens",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PaperLens", targets: ["PaperLens"])
    ],
    targets: [
        .executableTarget(name: "PaperLens")
    ]
)
