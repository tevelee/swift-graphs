// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FieldVerification",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(name: "Graphs", path: "../.."),
        .package(name: "GraphFields", path: ".."),
        .package(url: "https://github.com/pointfreeco/swift-compilation-testing", from: "0.1.0"),
    ],
    targets: [
        .testTarget(
            name: "FieldCompilationTests",
            dependencies: [
                .product(name: "Graphs", package: "Graphs"),
                .product(name: "GraphFields", package: "GraphFields"),
                .product(name: "CompilationTesting", package: "swift-compilation-testing"),
            ]
        )
    ]
)
