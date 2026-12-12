// swift-tools-version: 6.2
import PackageDescription

let graphs = Target.Dependency.product(name: "Graphs", package: "swift-graphs")
let package = Package(
    name: "GraphExamples",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "swift-graphs", path: "..", traits: ["GridGraph", "Optimization"])
    ],
    targets: [
        .executableTarget(name: "TrailMap", dependencies: [graphs]),
        .executableTarget(name: "ShiftPlanner", dependencies: [graphs]),
        .testTarget(name: "ExampleTests", dependencies: ["TrailMap", "ShiftPlanner"]),
    ]
)
