// swift-tools-version: 6.2
import PackageDescription

// Coverage-guided fuzz targets for libFuzzer. Build with a swift.org toolchain; see README.md.
let package = Package(
    name: "GraphFuzzing",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "swift-graphs", path: "..", traits: ["Full"])
    ],
    targets: [
        .executableTarget(name: "FuzzReaders", dependencies: [.product(name: "Graphs", package: "swift-graphs")]),
        .executableTarget(name: "FuzzAlgorithms", dependencies: [.product(name: "Graphs", package: "swift-graphs")]),
    ]
)
