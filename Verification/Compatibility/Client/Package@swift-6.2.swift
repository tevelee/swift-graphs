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
var products: [Target.Dependency] = [.product(name: "Graphs", package: "swift-graphs")]
#if os(macOS)
    // The 0.12.0 package predates the diagram product.
    if FileManager.default.fileExists(atPath: Context.packageDirectory + "/../swift-graphs/Sources/GraphsSwiftUI") {
        products.append(.product(name: "GraphsSwiftUI", package: "swift-graphs"))
    }
#endif

let package = Package(
    name: "Client",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(path: "../swift-graphs", traits: traits)
    ],
    targets: [
        .executableTarget(
            name: "Client",
            dependencies: products,
            swiftSettings: settings
        )
    ]
)
