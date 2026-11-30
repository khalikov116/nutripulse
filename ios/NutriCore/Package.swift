// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NutriCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NutriCore",
            targets: ["NutriCore"]
        )
    ],
    targets: [
        .target(
            name: "NutriCore",
            path: "Sources/NutriCore"
        ),
        .testTarget(
            name: "NutriCoreTests",
            dependencies: ["NutriCore"],
            path: "Tests/NutriCoreTests"
        )
    ]
)
