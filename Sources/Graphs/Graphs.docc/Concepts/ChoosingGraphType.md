# Choosing a Graph Type

Start with how your application identifies a vertex. Then check which operations you need.

## Choose from your data

| Your starting point | Representation | What identifies a vertex |
| --- | --- | --- |
| Pairs of values or edges you already own | `InlineGraph` | The value itself |
| IDs with editable records and costs | `KeyedGraph` | Your stable key |
| A mutable network with multiple independent properties | `AdjacencyList` | A descriptor from `addVertex()` |
| A function that generates next states | `LazyIncidenceGraph` | The state passed to the function |
| Rows of tiles or a rectangular board | `GridGraph` | An integer coordinate |
| A dense relation with frequent endpoint lookups | `AdjacencyMatrix` | A descriptor from `addVertex()` |
| Two known groups such as applicants and jobs | `BipartiteAdjacencyList` | A descriptor with a declared partition |
| A mathematical family, such as a path or a complete graph | `PathGraph`, `CompleteGraph` and other generators | Usually an integer |
| A graph you want to filter, reverse or annotate | A graph view | Usually the original vertex |

If you already own the storage, you can implement ``IncidenceGraph` to expose outgoing edges and endpoints. Add capabilities only when a query needs them. See <doc:GraphConcepts>.

## When the vertex is the data

Use ``InlineGraph` when equality of a vertex means identity. A pair of strings is enough to get started. To preserve an isolated vertex, supply the vertices separately.

```swift
// Swift Graphs checkout, default traits
import Graphs

let departures = ["A": ["B", "C"], "B": ["C"]]
let graph = InlineGraph(vertices: ["A", "B", "C", "D"]) { departures[$0, default: []] }
precondition(graph.vertexCount == 4)
precondition(graph.shortestPath(from: "A", to: "C")?.vertices == ["A", "C"])
precondition(graph.shortestPath(from: "A", to: "D") == nil)
```

Vertices must be hashable. Custom edges conform to ``EdgeProtocol` and can carry fields such as travel time. The edge-list initializer accepts edges without a hashing conformance. Adding a custom edge later requires equality. Equal edges share one descriptor, even when they occur multiple times. Give services unique IDs or use a keyed graph when you need to remove individual parallel services.

## When records change

Use ``KeyedGraph` when a name or ID stays the same while the record changes. Each vertex and edge has a value. Use `Void` and `()` when you need only identity. Each parallel edge has a distinct descriptor.

```swift
// Swift Graphs checkout, default traits
import Graphs

struct Module { var version: Int }
var modules = KeyedGraph<String, Module, Void>()
modules["App"] = Module(version: 1)
modules["Core"] = Module(version: 4)
modules.addEdge(from: "App", to: "Core", value: ())
modules["Core"]?.version = 5
let affected = modules.reversed().reachableVertices(from: "Core")
precondition(affected == ["Core", "App"])
```

Updating a record preserves its edges. Assigning `nil` to a key removes the vertex and its incident edges. Incoming edges are indexed. To minimize the value stored on a keyed edge, use `weight: .nonnegativeValue(\.self)` when every cost is nonnegative.

## When the graph owns the identifiers

Use ``AdjacencyList` when the library should allocate descriptors. Store them with your application records. Keep descriptors with the graph that created them.

```swift
// Swift Graphs checkout, default traits
import Graphs

var flights = AdjacencyList()
let home = flights.addVertex()
let hub = flights.addVertex()
flights.addEdge(from: home, to: hub)
flights.addEdge(from: home, to: hub)
precondition(flights.edgeCount == 2 && flights.outDegree(of: home) == 2)
```

The default list caches incoming and outgoing edges and stores typed properties. Use <doc:PropertiesAndPropertyMaps> to attach data. The configurable ``StorageBackedAdjacencyList` lets you change the storage while retaining the same graph operations. See <doc:ChoosingStorageBackend>.

The list, inline and keyed representations take O(V + E) storage. For a dense graph, ``AdjacencyMatrix` takes O(V²) space and provides expected constant-time edge lookup. Adding a second edge for the same ordered pair returns the original descriptor. Converting a list to a matrix can therefore collapse parallel edges. Build a dictionary from old vertex descriptors to new ones, then add edges through that dictionary and explicitly transfer any properties.

## When the graph is a rule

Use ``LazyIncidenceGraph` when you can compute successors cheaply or the search space is too large to enumerate. Limit searches on an infinite space to reachable goals or a finite region.

```swift
// Swift Graphs checkout, default traits
import Graphs

let tasks = LazyIncidenceGraph { (task: String) in task == "compile" ? ["link"] : [] }
precondition(tasks.unweightedDistance(from: "compile", to: "link") == 1)

let project = tasks.withVertices(["link", "lint", "compile"])
let order = project.topologicalSort()
precondition(order.isValid && order.sortedVertices.count == 3)
```

The Connectivity trait supplies topological sorting. Supply each vertex once, including isolated tasks. The view relies on you to provide a complete list.

For repeated searches, `memoized()` caches each row on first use. Copies share the cache. Use it in one execution context and call `invalidate()` when the neighbor rule changes. For a finite region, `snapshot(reachableFrom:)` captures the reachable outgoing incidences and endpoints as a directed graph. A graph with a vertex list also supports `snapshot()` for all components. Original descriptors can still index separate property maps.

## Specialized representations

- **GridGraph trait.** ``GridGraph` computes neighbors from coordinates. `GridGraph.cells(in: ["..#", ".", "#.."]) { $0 == "." }` excludes walls and missing cells in short rows. Compute nonuniform costs with an edge cost closure.
- **BipartiteGraph trait.** ``BipartiteAdjacencyList` rejects edges within the same partition. When you already have a graph, `bipartiteView()` validates it and preserves descriptors. The Optimization trait adds matching to either representation.
- **GraphFamilies trait.** `CompleteGraph(count: 5)` generates every ordered pair of distinct vertices. `CompleteGraph(m: 3, n: 3)` generates the nine left-to-right edges of K₃,₃. Use `CompleteBipartiteGraph(m: 3, n: 3)` for declared partitions and O(1) storage. Both generate edges on demand.

## See Also

- <doc:GraphConcepts>
- <doc:AlgorithmsCatalog>
- <doc:Architecture>
