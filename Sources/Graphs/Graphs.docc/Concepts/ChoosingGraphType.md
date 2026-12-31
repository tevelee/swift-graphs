# Choosing a Graph Type

Start with how your application identifies a vertex. Then check which operations you need.

## Choose from your data

| Your starting point | Representation | What identifies a vertex |
| --- | --- | --- |
| Pairs of values or edges you already own | `InlineGraph` | The value itself |
| Endpoint pairs with a single cost per edge | `WeightedGraph` | Your stable key |
| IDs with editable records and costs | `KeyedGraph` | Your stable key |
| A mutable network with multiple independent properties | `AdjacencyList` | A descriptor from `addVertex()` |
| A function that generates next states | `LazyIncidenceGraph` | The state passed to the function |
| Rows of tiles or a rectangular board | `GridGraph` | An integer coordinate |
| A dense relation with frequent endpoint lookups | `AdjacencyMatrix` | A descriptor from `addVertex()` |
| Two known groups such as applicants and jobs | `BipartiteAdjacencyList` | A descriptor with a declared partition |
| A mathematical family, such as a path or a complete graph | `PathGraph`, `CompleteGraph` and other generators | Usually an integer |
| A graph you want to filter, reverse or annotate | A graph view | Usually the original vertex |

If you already own the storage, you can implement ``IncidenceGraph`` to expose outgoing edges and endpoints. Add capabilities only when a query needs them. See <doc:GraphConcepts>.

## When the vertex is the data

Use ``InlineGraph`` when equality of a vertex means identity. A pair of strings is enough to get started. To preserve an isolated vertex, supply the vertices separately.

@Snippet(path: "Graphs/Snippets/IsolatedStation")

A list of pairs or edges works the same way. The listed vertices come first:

```swift
let ferries = InlineGraph(vertices: ["Island"], edges: [("A", "B"), ("B", "C")])
```

Vertices must be hashable. Custom edges conform to ``EdgeProtocol`` and can carry fields such as travel time. You can pass any such edge to the initializer or append it with `addEdge(_:)`. To check membership with `contains(edge:)` or remove an edge by value with `remove(edge:)`, the edge must conform to `Equatable`. Removing a value removes every equal occurrence. Give services unique IDs or use a keyed graph when you need to remove individual parallel services.

An inline graph is `Codable` when its vertices and edges are. Decoding restores isolated vertices, parallel edges and their order. Compare two graphs with `==`. They are equal when they have the same vertices and edges, whatever the order you added them in.

For a small graph written by hand, list the destinations of each vertex. An empty list keeps a vertex that no edge touches:

```swift
let modules: InlineGraph = ["App": ["UI", "Core"], "UI": ["Core"], "Mock": []]
```

You can also build the rows with conditions and loops:

```swift
let stops = InlineGraph {
    Vertex("Home", to: "School", "Park")
    Vertex("Park", to: "School")
    Vertex("Island")
}
```

If your app already defines `Vertex`, qualify the row as `Graphs.Vertex("Island")`. Here the declared rows come first and School is appended as a sink. Additional rows for the same vertex append outgoing edges, preserving parallel services.

If two services supply different routes, request both sets of rows concurrently.
A `Vertex` row can cross tasks when its value is `Sendable`. Append the results
in a fixed order so that the morning services appear first even when the
evening request finishes earlier.

```swift
import Graphs

func timetable(
    morning: @Sendable () async -> [Vertex<String>],
    evening: @Sendable () async -> [Vertex<String>]
) async -> InlineGraph<String, SimpleEdge<String>> {
    async let early = morning()
    async let late = evening()
    let rows = await early + late
    return InlineGraph {
        for row in rows { row }
    }
}
```

## When each edge carries one value

``WeightedGraph`` is shorthand for `KeyedGraph<Key, NoValue, Weight>`. Supply a tuple per directed edge. The endpoints create their own vertices, both here and in a later `addEdge(from:to:value:)`. List isolated vertices separately.

```swift
let trains = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let trip = trains.shortestPath(from: "Center", to: "Airport", weight: .value)
```

A keyed graph is `Codable` when its keys and values are. A weighted graph needs only `Codable` keys and weights, because it stores nothing on its vertices. Both graph types conform to `Equatable` when their vertex and edge values do. Equality compares the keys, endpoints and stored values, including each parallel edge, regardless of insertion order.

In a small graph written by hand, give the weight next to each destination:

```swift
let roads: WeightedGraph = ["SF": ["LA": 380, "Vegas": 570], "LA": ["Vegas": 270], "Island": [:]]
```

Use `.value` for the entire stored value. If your edges are already records with source and destination fields, `InlineGraph` with `.edge(\.minutes)` avoids copying them into a new representation.

Edges loaded at run time use the same tuples. Pass any sequence of them:

```swift
let trains = WeightedGraph(edges: timetable.map { ($0.from, $0.to, $0.minutes) })
```

Read or change a value by naming its two endpoints. With a default, this totals repeated pairs into one edge each:

@Snippet(path: "Graphs/Snippets/CountTrips")

Among parallel edges, a pair of endpoints stands for the earliest one, and `updateFirstEdge(from:to:value:)` replaces its value or inserts an edge. Call `removeEdges(from:to:)` to remove them all. Use `edges(from:to:)` for each edge’s own descriptor.

Convert every weight at once with `mapEdgeValues`. The edges keep their descriptors, so you can find a route by one measure and read it by another:

```swift
let hours = roads.mapEdgeValues { Double($0) / 100 }
```

On a graph with vertex records, `mapVertexValues` does the same for the records.

## When records change

Use ``KeyedGraph`` when a name or ID stays the same while the record changes. Each vertex and edge has a value. Use `NoValue` for either one when you need only identity. Edges without a value need just `addEdge(from:to:)`. Each parallel edge has a distinct descriptor.

@Snippet(path: "Graphs/Snippets/ModuleDependencies")

When the records are counts, you can build them as the trips arrive. Count visits at each stop and trips along each route in one pass.

```swift
let rides = [("Mill", "Park"), ("Park", "Dock"), ("Mill", "Park")]
var trips = KeyedGraph<String, Int, Int>()
for (start, end) in rides {
    trips[start, default: 0] += 1
    trips[end, default: 0] += 1
    trips[from: start, to: end, default: 0] += 1
}
```

Park appears in three rides, two of them from Mill. Reading `trips["Hill", default: 0]` returns zero and leaves Hill out of the graph. Editing the count adds Hill.

To remove everything that matches a condition, call `removeEdges(where:)` or `removeVertices(where:)`. ``InlineGraph`` and ``AdjacencyList`` have both too:

```swift
modules.removeVertices { _, module in module.version < 2 }
```

When a keyed graph uses `NoValue` for its edges, the condition can take just the descriptor. For example, `modules.removeEdges { $0.source == $0.destination }` removes self-loops. The same rule applies to keys in `removeVertices(where:)` when the vertices carry no value.

Updating a record preserves its edges. Assigning `nil` to a key removes the vertex and its incident edges. `GraphFormatter` saves and restores the keys and records, as described in <doc:PropertiesAndPropertyMaps#Saving-Keys-and-Stored-Values>. Incoming edges are indexed. Use `.value(\.minutes)` to read a field of an edge record. For signed data, see <doc:PropertiesAndPropertyMaps>.

## When the graph owns the identifiers

Use ``AdjacencyList`` when the library should allocate descriptors. Store them with your application records. Keep descriptors with the graph that created them.

Run `swift run ParallelFlights` to compare two flights with one direct route. An adjacency list keeps both departures. An adjacency matrix records whether that route exists.

@Snippet(path: "Graphs/Snippets/ParallelFlights")

The default list caches incoming and outgoing edges and stores typed properties. Use <doc:PropertiesAndPropertyMaps> to attach data. The configurable ``StorageBackedAdjacencyList`` lets you change the storage while retaining the same graph operations. See <doc:ChoosingStorageBackend>.

The list, inline and keyed representations take O(V + E) storage. For a dense graph, ``AdjacencyMatrix`` takes O(V²) space and finds an edge without scanning its row. In the other three, `edge(from:to:)` and `edges(from:to:)` scan the edges at an endpoint. Adding a second edge for the same ordered pair returns the original descriptor. Converting a list to a matrix can therefore collapse parallel edges. Build a dictionary from old vertex descriptors to new ones, then add edges through that dictionary and explicitly transfer any properties.

## When the graph is a rule

Use ``LazyIncidenceGraph`` when you can compute successors cheaply or the search space is too large to enumerate. Limit searches on an infinite space to reachable goals or a finite region.

@Snippet(path: "Graphs/Snippets/LazyTasks")

The Connectivity trait supplies topological sorting. Supply each vertex once, including isolated tasks. The view relies on you to provide a complete list.

For repeated searches, `memoized()` caches each row on first use. Use `memoized(capacity: 128)` to keep the 128 most recently accessed vertices. See <doc:ReusingResults> for caching search progress and complete routes. Copies share the cache. Use it in one execution context and call `invalidate()` when the neighbor rule changes. For a finite region, `snapshot(reachableFrom:)` captures the reachable outgoing incidences and endpoints as a directed graph. A graph with a vertex list also supports `snapshot()` for all components. Original descriptors can still index separate property maps.

## When the board controls movement

Enable the GridGraph trait. Use `.orthogonal` for moves across a shared side or `.all` to include diagonal moves. When several boards share a movement rule, name it with ``GridGraph/Directions``. The order of directions determines the order of the outgoing edges that stay on the board.

```swift
import Graphs

func board(moves: GridGraph.Directions = .orthogonal) -> GridGraph {
    GridGraph(width: 3, height: 3, allowedDirections: moves)
}

let moves: GridGraph.Directions = [.right, .down]
let start = GridGraph.Vertex(x: 0, y: 0)
let destinations = board(moves: moves).outgoingEdges(of: start).map(\.destination)
precondition(destinations == [.init(x: 1, y: 0), .init(x: 0, y: 1)])
```

Pass the same moves to `GridGraph.cells(in:allowedDirections:where:)` to exclude walls. To inspect the four sides before building a board, iterate `GridGraph.Directions.orthogonal`.

## Specialized representations

- **GridGraph trait.** ``GridGraph`` computes neighbors from coordinates. `GridGraph.cells(in: ["..#", ".", "#.."]) { $0 == "." }` excludes walls and missing cells in short rows. Compute nonuniform costs with an edge cost closure.
- **BipartiteGraph trait.** ``BipartiteAdjacencyList`` rejects edges within the same partition. When you already have a graph, `bipartiteView()` validates it and preserves descriptors. The Optimization trait adds matching to either representation.
- **GraphFamilies trait.** `CompleteGraph(vertexCount: 5)` generates every ordered pair of distinct vertices. `CompleteGraph(leftCount: 3, rightCount: 3)` generates the nine left-to-right edges of K₃,₃. Use `CompleteBipartiteGraph(leftCount: 3, rightCount: 3)` for declared partitions and O(1) storage. Both generate edges on demand.

Every built-in graph family can check an edge without generating the other edges.
For example, the last leaf in a star is just as cheap to check as the first.
On ``CompleteGraph``, `contains(edge:)` and `edges().contains(_:)` use the vertex hash tables
for expected constant time. The other built-in families take constant time.

```swift
let star = StarGraph(leafCount: 1_000_000)
let spoke = SimpleEdge(source: star.hub, destination: 999_999)
let pointsOutward = star.contains(edge: spoke) // true
```

## See Also

- <doc:GraphConcepts>
- <doc:AlgorithmsCatalog>
- <doc:Architecture>
