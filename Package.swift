// swift-tools-version: 5.9

import Foundation
import PackageDescription

let package = Package(
    name: "Graphs",
    platforms: [
        .iOS(.v13),
        .macCatalyst(.v13),
        .macOS(.v10_15),
        .watchOS(.v6),
        .tvOS(.v13),
        .visionOS(.v1)
    ],
    products: [
        .library(
            name: "Graphs",
            targets: ["Graphs"]
        ),
        .library(
            name: "GraphsUI",
            targets: ["GraphsUI"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-collections.git", from: "1.1.0"),
    ],
    targets: [
        .target(
            name: "Graphs",
            dependencies: [
                .product(name: "DequeModule", package: "swift-collections"),
                .product(name: "HashTreeCollections", package: "swift-collections"),
                .product(name: "HeapModule", package: "swift-collections"),
                .product(name: "OrderedCollections", package: "swift-collections")
            ]
        ),
        .target(
            name: "GraphsUI",
            dependencies: ["Graphs"]
        ),
        .testTarget(
            name: "GraphsTests",
            dependencies: ["Graphs"]
        ),
        .testTarget(
            name: "GraphsUITests",
            dependencies: ["Graphs", "GraphsUI"]
        ),
        .testTarget(
            name: "GraphsPublicInterfaceTests",
            dependencies: ["Graphs"]
        )
    ]
)

if ProcessInfo.processInfo.environment["GENERATING_DOCS"] != nil {
    package.dependencies.append(
        .package(url: "https://github.com/apple/swift-docc-plugin.git", from: "1.0.0")
    )
}
