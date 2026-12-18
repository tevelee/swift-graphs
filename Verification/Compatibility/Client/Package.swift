// swift-tools-version: 5.9
import PackageDescription

// Before SwiftPM traits, Graphs exposes the full surface by default.
let package = Package(
    name: "Client",
    platforms: [.macOS(.v13)],
    dependencies: [.package(path: "../swift-graphs")],
    targets: [
        .executableTarget(
            name: "Client",
            dependencies: [.product(name: "Graphs", package: "swift-graphs")],
            swiftSettings: [.define("FULL")]
        )
    ]
)
