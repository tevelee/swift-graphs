// swift-tools-version: 6.2
import PackageDescription

// Coverage-guided fuzz targets for libFuzzer. Build with a swift.org toolchain; see README.md.
let package = Package(
    name: "GraphFuzzing",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(path: "../Tests/GraphChecks"),
        .package(name: "swift-graphs", path: "..", traits: ["Full"])
    ],
    targets: [
        .target(name: "FuzzInputs", dependencies: ["GraphChecks"]),
        .testTarget(name: "FuzzInputsTests", dependencies: ["FuzzInputs"]),
        .executableTarget(name: "FuzzReaders", dependencies: ["FuzzInputs", .product(name: "Graphs", package: "swift-graphs")]),
        .executableTarget(name: "FuzzAlgorithms", dependencies: ["GraphChecks", "FuzzInputs", .product(name: "Graphs", package: "swift-graphs")]),
    ]
)
