// swift-tools-version: 6.2
import Foundation
import PackageDescription

let configuration = ProcessInfo.processInfo.environment["CLIENT_TRAITS"] ?? "default"
let traits: Set<Package.Dependency.Trait>
let settings: [SwiftSetting]
switch configuration {
    case "core":
        traits = []
        settings = [.define("CORE")]
    case "full":
        traits = ["Full"]
        settings = [.define("FULL")]
    default:
        traits = [.defaults]
        settings = []
}
let package = Package(
    name: "Client",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(path: "../swift-graphs", traits: traits)
    ],
    targets: [
        .executableTarget(
            name: "Client",
            dependencies: [.product(name: "Graphs", package: "swift-graphs")],
            swiftSettings: settings
        )
    ]
)
