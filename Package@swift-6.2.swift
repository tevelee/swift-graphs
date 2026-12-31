// swift-tools-version: 6.2

import Foundation
import PackageDescription

let generatingDocs = ProcessInfo.processInfo.environment["GENERATING_DOCS"] != nil

// SwiftPM 6.2 requires every listed trait to be enabled. SwiftPM 6.3
// includes the dependency when any of these algorithm families is enabled.
#if compiler(>=6.3)
let heapCondition: TargetDependencyCondition? = .when(traits: ["Pathfinding", "Connectivity", "Optimization", "Analysis"])
#else
let heapCondition: TargetDependencyCondition? = nil
#endif

let graphSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .define("GRAPHS_USES_TRAITS"),
    .define("GRAPHS_PATHFINDING", .when(traits: ["Pathfinding"])),
    .define("GRAPHS_ROUTING", .when(traits: ["Routing"])),
    .define("GRAPHS_CONNECTIVITY", .when(traits: ["Connectivity"])),
    .define("GRAPHS_OPTIMIZATION", .when(traits: ["Optimization"])),
    .define("GRAPHS_ANALYSIS", .when(traits: ["Analysis"])),
    .define("GRAPHS_PLANARITY", .when(traits: ["Planarity"])),
    .define("GRAPHS_TOURS", .when(traits: ["Tours"])),
    .define("GRAPHS_CLIQUES", .when(traits: ["Cliques"])),
    .define("GRAPHS_ISOMORPHISM", .when(traits: ["Isomorphism"])),
    .define("GRAPHS_GENERATION", .when(traits: ["Generation"])),
    .define("GRAPHS_SERIALIZATION", .when(traits: ["Serialization"])),
    .define("GRAPHS_GRID_GRAPH", .when(traits: ["GridGraph"])),
    .define("GRAPHS_BIPARTITE_GRAPH", .when(traits: ["BipartiteGraph"])),
    .define("GRAPHS_SPECIALIZED_STORAGE", .when(traits: ["SpecializedStorage"])),
    .define("GRAPHS_GRAPH_FAMILIES", .when(traits: ["GraphFamilies"])),
    .define("GRAPHS_DERIVED_GRAPHS", .when(traits: ["DerivedGraphs"])),
]

let package = Package(
    name: "Graphs",
    platforms: [
        .iOS(.v13),
        .macCatalyst(.v13),
        .macOS(.v10_15),
        .watchOS(.v6),
        .tvOS(.v13),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "Graphs",
            targets: ["Graphs"]
        ),
        .library(name: "GraphsSwiftUI", targets: ["GraphsSwiftUI"])
    ],
    traits: [
        .default(enabledTraits: generatingDocs ? ["Full"] : ["Pathfinding", "Connectivity", "Planarity", "DerivedGraphs"]),
        .trait(name: "Pathfinding"),
        .trait(name: "Routing", enabledTraits: ["Pathfinding"]),
        .trait(name: "Connectivity"),
        .trait(name: "Optimization"),
        .trait(name: "Analysis"),
        .trait(name: "Planarity"),
        .trait(name: "Tours"),
        .trait(name: "Cliques"),
        .trait(name: "Isomorphism"),
        .trait(name: "Generation"),
        .trait(name: "Serialization"),
        .trait(name: "GridGraph"),
        .trait(name: "BipartiteGraph"),
        .trait(name: "SpecializedStorage"),
        .trait(name: "GraphFamilies"),
        .trait(name: "DerivedGraphs"),
        .trait(name: "Full", enabledTraits: [
            "Pathfinding",
            "Routing",
            "Connectivity",
            "Optimization",
            "Analysis",
            "Planarity",
            "Tours",
            "Cliques",
            "Isomorphism",
            "Generation",
            "Serialization",
            "GridGraph",
            "BipartiteGraph",
            "SpecializedStorage",
            "GraphFamilies",
            "DerivedGraphs",
        ]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-collections.git", from: "1.1.0"),
    ],
    targets: [
        .target(name: "GraphsSwiftUI", dependencies: ["Graphs"]),
        .testTarget(name: "GraphsSwiftUITests", dependencies: ["GraphsSwiftUI", "Graphs"]),
        .target(
            name: "Graphs",
            dependencies: [
                .product(name: "DequeModule", package: "swift-collections"),
                .product(name: "HashTreeCollections", package: "swift-collections"),
                .product(name: "HeapModule", package: "swift-collections", condition: heapCondition),
                .product(name: "OrderedCollections", package: "swift-collections"),
            ],
            swiftSettings: graphSettings
        ),
        .testTarget(
            name: "GraphsTests",
            dependencies: ["Graphs"],
            swiftSettings: graphSettings
        ),
        .testTarget(
            name: "GraphsPublicInterfaceTests",
            dependencies: ["Graphs"],
            swiftSettings: graphSettings
        ),
    ]
)

if generatingDocs {
    package.dependencies.append(
        .package(url: "https://github.com/apple/swift-docc-plugin.git", from: "1.0.0")
    )
}

let propertyTests = ProcessInfo.processInfo.environment["GRAPHS_PROPERTY_TESTS"]
if propertyTests == "only" {
    package.targets.removeAll { $0.type == .test }
}
if propertyTests == "1" || propertyTests == "only" {
    package.dependencies.append(
        .package(url: "https://github.com/x-sheep/swift-property-based.git", from: "2.1.0")
    )
    package.targets.append(contentsOf: [
        .target(name: "GraphChecks", path: "Tests/GraphChecks/Sources/GraphChecks"),
        .testTarget(
            name: "GraphsPropertyTests",
            dependencies: [
                "GraphChecks",
                "Graphs",
                .product(name: "PropertyBased", package: "swift-property-based"),
            ],
            swiftSettings: graphSettings
        ),
    ])
}

#if os(macOS)
if ProcessInfo.processInfo.environment["GRAPHS_SNAPSHOT_TESTS"] == "1" {
    package.dependencies.append(
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing.git", from: "1.18.0")
    )
    package.targets.append(
        .target(
            name: "DiagramGallery",
            dependencies: ["Graphs", "GraphsSwiftUI"],
            path: "Examples/Sources/DiagramGallery"
        )
    )
    package.targets.append(
        .testTarget(
            name: "GraphDiagramSnapshotTests",
            dependencies: [
                "DiagramGallery",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        )
    )
}
#endif
