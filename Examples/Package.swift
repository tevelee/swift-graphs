// swift-tools-version: 6.2
import PackageDescription

let graphs = Target.Dependency.product(name: "Graphs", package: "swift-graphs")
let package = Package(
    name: "GraphExamples",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "swift-graphs", path: "..", traits: ["GridGraph", "Optimization", "Advanced"]),
        .package(url: "https://github.com/apple/swift-algorithms.git", from: "1.0.0"),
    ],
    targets: [
        .executableTarget(name: "TrailMap", dependencies: [graphs]),
        .executableTarget(name: "ShiftPlanner", dependencies: [graphs]),
        .executableTarget(
            name: "LANParty",
            dependencies: [graphs, .product(name: "Algorithms", package: "swift-algorithms")]
        ),
        .testTarget(name: "ExampleTests", dependencies: ["TrailMap", "ShiftPlanner", "LANParty"]),
    ]
)

#if os(macOS)
    let diagrams = Target.Dependency.product(name: "GraphsSwiftUI", package: "swift-graphs")
    package.targets.append(contentsOf: [
        .target(name: "DiagramGallery", dependencies: [graphs, diagrams]),
        .executableTarget(name: "DiagramStudio", dependencies: [graphs, diagrams, "DiagramGallery"]),
        .testTarget(name: "DiagramStudioTests", dependencies: [graphs, diagrams, "DiagramStudio"]),
    ])
#endif
