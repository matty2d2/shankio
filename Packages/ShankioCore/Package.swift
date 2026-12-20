// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShankioCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "ShankioCore", targets: ["ShankioCore"])
    ],
    targets: [
        .target(
            name: "ShankioCore",
            path: "Sources/ShankioCore"
        ),
        .testTarget(
            name: "ShankioCoreTests",
            dependencies: ["ShankioCore"],
            path: "Tests/ShankioCoreTests"
        )
    ]
)
