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

Each declaration generates a private property key and accessors backed by the standard property bag. The initializer supplies the shared default for missing values. Use explicit property types for keys that also need to be named in serialization. Run `swift test --package-path Macros` from the repository root.
