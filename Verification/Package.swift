// swift-tools-version: 6.2
import Foundation
import PackageDescription

let completionTests = ProcessInfo.processInfo.environment["GRAPHS_COMPLETION_TESTS"]
// SwiftPM's test filter limits execution but still builds unrelated targets.
let completionsOnly = completionTests == "only"
let profile = completionsOnly ? ProcessInfo.processInfo.environment["GRAPHS_COMPLETION_PROFILE"] ?? "full" : "full"
let graphs: Package.Dependency
switch profile {
case "core": graphs = .package(name: "swift-graphs", path: "..", traits: [])
case "default": graphs = .package(name: "swift-graphs", path: "..")
case "Tours", "Cliques", "Isomorphism": graphs = .package(name: "swift-graphs", path: "..", traits: [.trait(name: profile)])
case "full": graphs = .package(name: "swift-graphs", path: "..", traits: ["Full"])
default: fatalError("Unknown completion profile \(profile)")
}

let package = Package(
    name: "GraphVerification",
    platforms: [.macOS(.v13)],
    dependencies: completionsOnly ? [graphs] : [
        .package(path: "../Tests/GraphChecks"),
        graphs,
        .package(url: "https://github.com/apple/swift-algorithms.git", from: "1.2.1"),
    ],
    targets: completionsOnly ? [] : [
        .target(name: "VerificationEngine"),
        .testTarget(name: "VerificationEngineTests", dependencies: ["VerificationEngine"]),
        .target(name: "VerificationModel", dependencies: ["GraphChecks"]),
        .target(
            name: "GraphVerification",
            dependencies: ["VerificationEngine", "VerificationModel", "GraphChecks", .product(name: "Algorithms", package: "swift-algorithms")]
        ),
        .executableTarget(name: "GraphVerifier", dependencies: ["VerificationEngine", "GraphVerification"]),
        .testTarget(name: "GraphVerifierTests", dependencies: ["GraphVerification", "VerificationEngine", "VerificationModel"]),
        .executableTarget(name: "GraphProbe", dependencies: ["VerificationEngine", "VerificationModel", .product(name: "Graphs", package: "swift-graphs")]),
        .testTarget(
            name: "GraphProbeTests",
            dependencies: ["GraphProbe", "GraphVerification", "VerificationEngine", "VerificationModel", .product(name: "Graphs", package: "swift-graphs")]
        ),
    ]
)

if completionTests == "1" || completionsOnly {
    package.dependencies.append(
        .package(url: "https://github.com/tevelee/swift-completion-testing.git", from: "0.3.0")
    )
    package.dependencies.append(
        .package(url: "https://github.com/pointfreeco/swift-compilation-testing", from: "0.1.0")
    )
    var settings: [SwiftSetting] = []
    if profile != "default" && profile != "full" { settings.append(.define("CORE_COMPLETIONS")) }
    for family in ["Tours", "Cliques", "Isomorphism"] where profile == family || profile == "full" {
        settings.append(.define("\(family.uppercased())_COMPLETIONS"))
    }
    if profile == "full" { settings.append(.define("FULL_COMPLETIONS")) }
    package.targets.append(
        .testTarget(
            name: "GraphCompletionTests",
            dependencies: [
                .product(name: "Graphs", package: "swift-graphs"),
                .product(name: "CompletionTesting", package: "swift-completion-testing"),
            ],
            exclude: profile == "full" ? [] : ["AlgorithmCompletionTests.swift", "GraphMemberCompletionTests.swift"],
            swiftSettings: settings
        )
    )
    package.targets.append(
        .testTarget(
            name: "GraphCompilationTests",
            dependencies: [
                .product(name: "Graphs", package: "swift-graphs"),
                .product(name: "CompilationTesting", package: "swift-compilation-testing"),
                .product(name: "CompletionTesting", package: "swift-completion-testing"),
            ],
            swiftSettings: settings
        )
    )

    if profile == "full" {
        package.dependencies.append(
            .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7")
        )
        if completionsOnly { package.targets.append(.target(name: "VerificationEngine")) }
        package.targets.append(
            .testTarget(
                name: "GraphSnapshotTests",
                dependencies: [
                    "VerificationEngine",
                    .product(name: "Graphs", package: "swift-graphs"),
                    .product(name: "InlineSnapshotTesting", package: "swift-snapshot-testing"),
                ]
            )
        )
    }
}
