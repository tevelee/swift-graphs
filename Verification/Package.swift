// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GraphVerification",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(path: "../Tests/GraphChecks"),
        .package(name: "swift-graphs", path: "..", traits: ["Full"]),
        .package(url: "https://github.com/apple/swift-algorithms.git", from: "1.2.1"),
    ],
    targets: [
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
