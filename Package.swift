// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ITermuxCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ITermuxCore", targets: ["ITermuxCore"]),
        .executable(name: "ITermuxMacOS", targets: ["ITermuxMacOS"])
    ],
    targets: [
        .target(name: "ITermuxCore"),
        .executableTarget(
            name: "ITermuxMacOS",
            dependencies: ["ITermuxCore"],
            path: "Sources/ITermuxMacOS"
        ),
        .testTarget(name: "ITermuxCoreTests", dependencies: ["ITermuxCore"])
    ]
)
