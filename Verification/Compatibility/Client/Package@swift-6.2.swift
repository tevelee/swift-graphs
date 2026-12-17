// swift-tools-version: 6.2
import Foundation
import PackageDescription

let full = ProcessInfo.processInfo.environment["CLIENT_TRAITS"] == "full"
let package = Package(
    name: "Client",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(path: "../swift-graphs", traits: full ? ["Full"] : [.defaults])
    ],
    targets: [
        .executableTarget(
            name: "Client",
            dependencies: [.product(name: "Graphs", package: "swift-graphs")],
            swiftSettings: full ? [.define("FULL")] : []
        )
    ]
)
