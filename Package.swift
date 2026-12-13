// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ITermuxCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ITermuxCore", targets: ["ITermuxCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", exact: "1.19.0")
    ],
    targets: [
        .target(
            name: "ITermuxCore",
            dependencies: [
                .product(name: "SwiftTerm", package: "SwiftTerm")
            ]
        ),
        .testTarget(name: "ITermuxCoreTests", dependencies: ["ITermuxCore"])
    ]
)
