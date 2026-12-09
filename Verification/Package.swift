// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GraphVerification",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "swift-graphs", path: "..", traits: ["Full"]),
        .package(url: "https://github.com/apple/swift-algorithms.git", from: "1.2.1"),
    ],
    targets: [
        .target(name: "VerificationModel"),
        .executableTarget(name: "GraphVerifier", dependencies: ["VerificationModel", .product(name: "Algorithms", package: "swift-algorithms")]),
        .testTarget(name: "GraphVerifierTests", dependencies: ["GraphVerifier", "VerificationModel"]),
        .executableTarget(name: "GraphProbe", dependencies: ["VerificationModel", .product(name: "Graphs", package: "swift-graphs")]),
        .testTarget(name: "GraphProbeTests", dependencies: ["GraphProbe", "VerificationModel"]),
    ]
)
