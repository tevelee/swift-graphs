// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DAGsProposal",
    platforms: [.macOS(.v13)],
    dependencies: [.package(name: "swift-graphs", path: "../..", traits: ["Connectivity", "GraphFamilies"])],
    targets: [.executableTarget(name: "Explore", dependencies: [.product(name: "Graphs", package: "swift-graphs")])]
)
