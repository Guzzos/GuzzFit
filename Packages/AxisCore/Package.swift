// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "AxisCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "AxisCore",
            targets: ["AxisCore"]
        ),
        .executable(
            name: "axis-golden",
            targets: ["AxisGoldenCLI"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
    ],
    targets: [
        .target(
            name: "AxisCore",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            swiftSettings: [
                .define("SQLITE_ENABLE_FTS5"),
            ]
        ),
        .executableTarget(
            name: "AxisGoldenCLI",
            dependencies: ["AxisCore"]
        ),
        .testTarget(
            name: "AxisCoreTests",
            dependencies: ["AxisCore"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
