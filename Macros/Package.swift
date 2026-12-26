// swift-tools-version: 6.0
import CompilerPluginSupport
import PackageDescription

// SwiftSyntax 603 recognizes the empty message Swift 6.3 sends at plugin shutdown.
#if compiler(>=6.3)
    let syntaxVersion: Version = "603.0.0"
#else
    let syntaxVersion: Version = "600.0.0"
#endif

let package = Package(
    name: "GraphFields",
    platforms: [.macOS(.v10_15), .iOS(.v13), .watchOS(.v6), .tvOS(.v13)],
    products: [.library(name: "GraphFields", targets: ["GraphFields"])],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: syntaxVersion),
        .package(url: "https://github.com/pointfreeco/swift-macro-testing", from: "0.7.0"),
        .package(name: "Graphs", path: ".."),
    ],
    targets: [
        .macro(
            name: "FieldMacros",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ]
        ),
        .target(name: "GraphFields", dependencies: ["FieldMacros"]),
        .testTarget(
            name: "FieldExpansionTests",
            dependencies: [
                "FieldMacros",
                .product(name: "MacroTesting", package: "swift-macro-testing"),
            ]
        ),
        .testTarget(name: "GraphFieldsTests", dependencies: ["GraphFields", .product(name: "Graphs", package: "Graphs")]),
    ]
)
