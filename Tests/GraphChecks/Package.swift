// swift-tools-version: 6.2
import PackageDescription

// Standalone runners import these same sources without exporting a product from Graphs.
let package = Package(
    name: "GraphChecks",
    products: [.library(name: "GraphChecks", targets: ["GraphChecks"])],
    targets: [.target(name: "GraphChecks")]
)
