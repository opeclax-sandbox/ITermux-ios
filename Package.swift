// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ITermuxCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ITermuxCore", targets: ["ITermuxCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", exact: "1.19.0"),
        .package(url: "https://github.com/orlandos-nl/Citadel.git", exact: "0.12.1"),
        .package(url: "https://github.com/Wellz26/swift-nio-ssh.git", "0.3.4"..<"0.4.0"),
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.81.0")
    ],
    targets: [
        .target(
            name: "ITermuxCore",
            dependencies: [
                .product(name: "SwiftTerm", package: "SwiftTerm"),
                .product(name: "Citadel", package: "Citadel"),
                .product(name: "NIOSSH", package: "swift-nio-ssh"),
                .product(name: "NIO", package: "swift-nio")
            ]
        ),
        .testTarget(name: "ITermuxCoreTests", dependencies: ["ITermuxCore"])
    ]
)
