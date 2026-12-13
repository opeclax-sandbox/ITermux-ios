// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ITermuxMacOS",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ITermuxMacOS", targets: ["ITermuxMacOS"])
    ],
    dependencies: [
        .package(name: "ITermuxCore", path: "..")
    ],
    targets: [
        .target(
            name: "ITermuxPTY",
            path: "Sources/ITermuxPTY",
            publicHeadersPath: "include",
            linkerSettings: [.linkedLibrary("util")]
        ),
        .executableTarget(
            name: "ITermuxMacOS",
            dependencies: [
                .product(name: "ITermuxCore", package: "ITermuxCore"),
                "ITermuxPTY"
            ],
            path: "Sources/ITermuxMacOS"
        )
    ]
)
