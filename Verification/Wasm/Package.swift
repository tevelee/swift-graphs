// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GraphWasmChecks",
    dependencies: [.package(name: "swift-graphs", path: "../..", traits: ["Full"])],
    targets: [
        .executableTarget(
            name: "GraphWasmChecks",
            dependencies: [.product(name: "Graphs", package: "swift-graphs")]
        )
    ]
)
