# Pluggable Architecture

Learn how Swift Graphs enables swapping storage backends, property systems, and algorithms without breaking code.

## Overview

One of Swift Graphs' most powerful features is **pluggability** - the ability to swap components independently. Storage backends, property systems, and algorithms are all interchangeable through well-defined interfaces.

## What Makes Components Pluggable?

### Dependency Inversion

Components depend on **abstractions** (protocols), not concrete types:

```swift
// ❌ Tight coupling - can't swap
class Graph {
    var storage: ArrayStorage  // Hardcoded to Array
}

// ✅ Loose coupling - pluggable
struct Graph<Storage: VertexStorage> {
    var storage: Storage  // Any storage type
}
```

### Generic Parameters

Swift Graphs uses generics to allow component substitution:

```swift
struct StorageBackedAdjacencyList<
    VertexStore: VertexStorage,
    EdgeStore: EdgeStorage<VertexStore.Vertex>,
    VertexPropertyStore: MutablePropertyMap<VertexStore.Vertex, VertexPropertyValues>,
    EdgePropertyStore: MutablePropertyMap<EdgeStore.Edge, EdgePropertyValues>
>
```

**Result:** Each component can be swapped independently in the expert
``StorageBackedAdjacencyList``. Most code should use the concrete
``AdjacencyList`` configuration and depend on graph capability protocols.

## Pluggable Storage Backends

Storage determines how vertices and edges are physically stored in memory.

### Vertex Storage

A ``VertexStorage`` creates vertex descriptors and lists the live ones:

```swift
public protocol VertexStorage {
    associatedtype Vertex: Hashable
    associatedtype Vertices: Sequence<Vertex>

    mutating func addVertex() -> Vertex
    mutating func remove(vertex: Vertex)
    func contains(_ vertex: Vertex) -> Bool
    func vertices() -> Vertices
    var vertexCount: Int { get }
}
```

``AdjacencyList`` uses ``OrderedVertexStorage``. It lists vertices in insertion order, and adding or looking up a vertex takes expected constant time. Its descriptors are opaque ``OrderedVertexStorage/Vertex`` values. A removed descriptor is never handed out again, so an old one cannot refer to a new vertex by mistake.

### Edge Storage

An ``EdgeStorage`` keeps the endpoints of each edge and lists the edges on either side of a vertex:

```swift
public protocol EdgeStorage<Vertex> {
    associatedtype Vertex: Hashable
    associatedtype Edge: Hashable
    associatedtype Edges: Sequence<Edge>
    associatedtype OutgoingEdges: Sequence<Edge> = Edges
    associatedtype IncomingEdges: Sequence<Edge> = Edges

    mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge>
    mutating func remove(edge: Edge)
    func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)?
    func edges() -> Edges
    var edgeCount: Int { get }

    func outgoingEdges(of vertex: Vertex) -> OutgoingEdges
    func outDegree(of vertex: Vertex) -> Int
    func incomingEdges(of vertex: Vertex) -> IncomingEdges
    func inDegree(of vertex: Vertex) -> Int
}
```

Implement ``EdgeStorage/addEdgeWithChanges(from:to:)`` to report any displaced edges and their old endpoints. An append-only insertion returns `EdgeInsertion(edge: edge)`. The store gains `addEdge(from:to:)` automatically, without scanning prior edges.

### Built-In Edge Storage Implementations

An ``OrderedEdgeStorage`` maps each edge descriptor to its endpoints.
Listing a vertex’s incoming or outgoing edges scans the whole table.
``IndexedOrderedEdgeStorage`` also keeps both incidence rows for each vertex
that has edges. It provides expected constant-time row lookup.

```swift
var roads = IndexedOrderedEdgeStorage<Int>()
let road = roads.addEdge(from: 1, to: 2)
precondition(roads.outgoingEdges(of: 1).first == road)
```

Use ``EdgeStorage/indexed()`` to build the same indexes over an
existing store. The wrapper keeps the underlying edge descriptors and
updates the affected rows when you add or remove an edge.

```swift
var roads = OrderedEdgeStorage<Int>()
let road = roads.addEdge(from: 1, to: 2)
let indexed = roads.indexed()
precondition(indexed.incomingEdges(of: 2).first == road)
```

### Custom Storage Backends

Conform to a storage protocol and pass the value to ``AdjacencyListWithStores``. Algorithms work with the result as they do with an ``AdjacencyList``. Run `swift run CustomStorage` to try this one.

@Snippet(path: "Graphs/Snippets/CustomStorage")

The graph removes the edges and properties of a vertex before the store can hand out its number again. A store can also keep its vertices outside the process. Its methods are synchronous and cannot throw, so load what they need first.

### Composing Storage

Storage types can be composed:

```swift
// Basic storage
let storage = OrderedEdgeStorage<Int>()
    .indexed()                   // Index incoming and outgoing edges
```

**Pattern:** Chain wrappers to add features. Your own storage can wrap another one in the same way, for example to add locking or metrics.

## Pluggable Property Systems

Properties separate **structure** (graph topology) from **data** (vertex/edge attributes).

### Property Maps

``PropertyMap`` requires a readable subscript. ``MutablePropertyMap`` adds a setter
and provides a default removal operation. Each implementation chooses its key
requirements. ``DictionaryPropertyMap`` uses hashable keys and supplies the
default storage for ``AdjacencyList``. Grid vertex maps use row-major array storage.

See <doc:PropertiesAndPropertyMaps> for a runnable example of an array-backed
map with non-hashable vertices and an external edge-cost map.

### Computed Properties via Graph Wrappers

For computed properties, use `ComputedVertexPropertyGraph` and `ComputedEdgePropertyGraph`:

```swift
enum Degree: VertexProperty { static let defaultValue = 0 }

// Compute vertex properties on-demand
let graphWithDegree = graph.withVertexProperty(for: Degree.self) { vertex, graph in
    graph.degree(of: vertex)
}

// Access computed property
let degree = graphWithDegree[vertex][Degree.self]
```

**These are graph wrappers, not property maps** - they wrap the base graph and provide computed properties.

### Creating Custom Property Maps

You can create custom property map implementations by conforming to `PropertyMap` or `MutablePropertyMap`:

```swift
/// Example: Array-based property map for integer keys
struct ArrayPropertyMap<Value>: MutablePropertyMap {
    typealias Key = Int
    
    private var storage: [Value]
    private let defaultValue: Value
    
    init(defaultValue: Value) {
        self.storage = []
        self.defaultValue = defaultValue
    }
    
    subscript(key: Int) -> Value {
        get { key < storage.count ? storage[key] : defaultValue }
        set {
            if key >= storage.count {
                storage.append(contentsOf: repeatElement(defaultValue, count: key - storage.count + 1))
            }
            storage[key] = newValue
        }
    }
}
```

**Use case:** When vertex/edge IDs are sequential integers, array-based storage can be more efficient than dictionary-based.

## Pluggable Algorithms

Algorithms are selected at the call site through the **strategy pattern**.

### Algorithm Selection

Choose a shortest path strategy based on what you know about the edge weights and the destination.

```swift
// Choose Dijkstra
let path = graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.weight))))

// Choose A* with heuristic
let estimated = graph.shortestPath(from: a, to: b, using: .aStar(
    weight: .nonnegative(.property(\.weight)),
    heuristic: .manhattanDistance(to: b, of: \.coordinate)
))

// Choose Bellman-Ford for negative weights
let signed = graph.shortestPath(from: a, to: b, using: .bellmanFord(weight: .property(\.weight)))
```

### Replace one decision

A strategy can accept another strategy. For example, `isTree` can combine two tests. The connectivity check runs first, so a disconnected graph can skip the cycle search.

```swift
let tree = graph.isTree(
    using: .composite(connectedAlgorithm: .bfs(), cyclicAlgorithm: .unionFind())
)
```

A comparison closure is enough when the only choice is which vertex goes first. With Analysis, `.greedy().ordered { priority($0) > priority($1) }` keeps the greedy coloring rule and gives high-priority vertices first choice of color. To reuse an ordering across operations, pass a `VertexOrderingAlgorithm` to `ordered(using:)`. See <doc:AlgorithmInterfaces> for a runnable example.

### Multiple Implementations, Same Interface

All implementations conform to the same protocol:

```swift
public protocol ShortestPathAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Event

    func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}
```

The cost belongs to the strategy, so `.bfs()` needs none and `.dijkstra(weight:)` takes one.

**Benefit:** Swap algorithms without changing calling code.

### Custom Algorithms

Conform your own type to the same protocol and pass it to `using:`. It then works with every graph that has the capabilities it asks for. See <doc:AlgorithmInterfaces> for a complete example and <doc:AddingAnAlgorithm> for the steps to add one to the library.

## Composition Examples

### Graph with Computed Properties

```swift
// Use graph wrappers for computed properties
let baseGraph = AdjacencyList()  // Add vertices and edges

// Wrap with computed label property
enum ComputedLabel: VertexProperty {
    static let defaultValue = ""
}

let graphWithLabels = baseGraph.withVertexProperty(for: ComputedLabel.self) { vertex, graph in
    "Vertex \(vertex)"
}

// Access computed property
print(graphWithLabels[vertex][ComputedLabel.self])  // "Vertex 0"
```

### One function for every graph

Ask for capabilities instead of a concrete type. The same code then works with an ``AdjacencyList``, a grid, a view or a graph with your own storage:

```swift
func findPath<G: IncidenceGraph>(
    in graph: G,
    from start: G.VertexDescriptor,
    to goal: G.VertexDescriptor
) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? where G.VertexDescriptor: Hashable {
    graph.shortestPath(from: start, to: goal, using: .bfs())
}
```

## Benefits of Pluggability

### 1. Flexibility

Choose components based on requirements:

```swift
// The default. Finds the edges on both sides of a vertex quickly.
let indexed = AdjacencyList()

// Keeps no index. Listing the edges of a vertex scans all of them.
let compact = AdjacencyListWithEdges(edgeStorage: OrderedEdgeStorage())
```

### 2. Performance Optimization

Swap implementations for performance:

```swift
// Sparse graph - adjacency list (O(V+E) space)
let sparse = AdjacencyList()

// Dense graph - adjacency matrix (O(V²) space, O(1) edge lookup)
let dense = AdjacencyMatrix()

// Same algorithm code, different performance characteristics
```

### 3. Testing

A function that asks for capabilities needs no mock. Pass it a small ``InlineGraph`` with a known answer:

```swift
let line = InlineGraph(edges: [(1, 2), (2, 3)])
precondition(findPath(in: line, from: 1, to: 3)?.vertices == [1, 2, 3])
```

### 4. Extensibility

Add your own storage, property maps and algorithms without changing the library, as the sections above show.

## Common Patterns

### Choosing the edge store

``AdjacencyListWithEdges`` lets the compiler infer the edge store from the
initializer. With the `SpecializedStorage` trait, a binary store also supplies
positional child operations.

```swift
var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
let root = tree.addVertex()
let child = tree.addVertex()
tree.setLeftNeighbor(of: root, to: child)
```

## Design Guidelines

### When to Use Pluggability

**Use when:**
- Multiple implementations are useful (storage backends, algorithms)
- Performance trade-offs exist (sparse vs. dense)
- Testing requires mocking
- Users might extend with custom implementations

**Don't use when:**
- Only one implementation makes sense
- Abstraction adds complexity without benefit
- Performance cost of indirection is significant

### Designing Pluggable Components

1. **Define minimal protocol** - Only essential operations
2. **Use associated types** - Allow implementation flexibility
3. **Provide defaults** - Common configurations should be easy
4. **Document requirements** - Complexity, thread-safety, etc.
5. **Test with multiple implementations** - Ensure protocol is sufficient

## Next Steps

Now that you understand pluggability:

- Learn about <doc:AlgorithmInterfaces> - Creating custom algorithms
- Explore <doc:PropertiesAndPropertyMaps> - Property system in depth
- Study <doc:Architecture> - How components fit together

## See Also

- <doc:Architecture>
- <doc:AlgorithmInterfaces>
- <doc:PropertiesAndPropertyMaps>
- ``AdjacencyList``
- ``PropertyMap``
