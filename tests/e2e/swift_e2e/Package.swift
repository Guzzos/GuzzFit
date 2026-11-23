// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "AxisE2ETests",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    dependencies: [
        .package(path: "../../../Packages/AxisCore"),
    ],
    targets: [
        .testTarget(
            name: "AxisE2ETests",
            dependencies: [
                .product(name: "AxisCore", package: "AxisCore"),
            ],
            swiftSettings: [
                .define("SQLITE_ENABLE_FTS5"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
