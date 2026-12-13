// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ITermuxCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ITermuxCore", targets: ["ITermuxCore"])
    ],
    targets: [
        .target(name: "ITermuxCore"),
        .testTarget(name: "ITermuxCoreTests", dependencies: ["ITermuxCore"])
    ]
)
