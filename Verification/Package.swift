// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GraphVerification",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "swift-graphs", path: "..", traits: ["Full"]),
    ],
    targets: [
        .target(name: "VerificationModel"),
        .executableTarget(name: "GraphProbe", dependencies: ["VerificationModel", .product(name: "Graphs", package: "swift-graphs")]),
        .testTarget(name: "GraphProbeTests", dependencies: ["GraphProbe", "VerificationModel"]),
    ]
)
