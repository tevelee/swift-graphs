# Optional property macros

From a local checkout, add `.package(path: "swift-graphs/Macros")` and depend on its `GraphFields` product alongside Graphs. The main package has no macro dependency. The macro package requires Swift 6.0 or later.

```swift
import Graphs
import GraphFields

extension EdgePropertyValues {
    @EdgeField var minutes: UInt = 1
}
extension VertexPropertyValues {
    @VertexField var city: String = ""
}
```

Each declaration generates a private property key and accessors backed by the standard property bag. The initializer supplies the shared default for missing values. Use explicit property types for keys that also need to be named in serialization.

## Testing

Run `swift test --package-path Macros` from the repository root to exercise the fields on a graph and check their expansions with [MacroTesting](https://github.com/pointfreeco/swift-macro-testing). The [inline snapshots](Tests/FieldExpansionTests/FieldExpansionTests.swift) show the generated keys, accessors and defaults, along with the diagnostics for invalid declarations. Recording is disabled. Review changes to the generated Swift before updating the expectations.

Run `swift test --package-path Macros/Verification` with Swift 6.3 to check the diagnostics a client sees when a field lacks a type or default. The separate test package loads the compiler plugin through [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing). It keeps the macro package usable with Swift 6.0 and lets it use its own SwiftSyntax version.
