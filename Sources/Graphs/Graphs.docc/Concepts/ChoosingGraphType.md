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
| A large map or network that ships with your app or comes from a server | `PackedGraph` | Its position in the graph |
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

Vertices must be hashable. Custom edges conform to ``EdgeProtocol`` and can carry fields such as travel time. The edge-list initializer accepts edges without a hashing conformance. Adding a custom edge later requires equality. Equal edges share one descriptor, even when they occur multiple times. Give services unique IDs or use a keyed graph when you need to remove individual parallel services.

An inline graph is `Codable` when its vertices and edges are. Decoding restores isolated vertices, parallel edges and their order.

For a small graph written by hand, use one row per vertex. A row without destinations declares a vertex even when no edge touches it.

```swift
let stops = InlineGraph {
    Vertex("Home", to: "School", "Park")
    Vertex("Park", to: "School")
    Vertex("Island")
}
```

If your app already defines `Vertex`, qualify the row as `Graphs.Vertex("Island")`. Here the declared rows come first and School is appended as a sink. Additional rows for the same vertex append outgoing edges, preserving parallel services.

## When each edge carries one value

``WeightedGraph`` is shorthand for `KeyedGraph<Key, Void, Weight>`. Supply a tuple per directed edge. The endpoints create their own vertices, both here and in a later `addEdge(from:to:value:)`. List isolated vertices separately.

```swift
let trains = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let trip = trains.shortestPath(from: "Center", to: "Airport", weight: .value)
```

A keyed graph is `Codable` when its keys and values are. A weighted graph needs only `Codable` keys and weights, because it stores nothing on its vertices.

Use `.value` for the entire stored value. If your edges are already records with source and destination fields, `InlineGraph` with `.edge(\.minutes)` avoids copying them into a new representation.

Edges loaded at run time use the same tuples. Pass any sequence of them:

```swift
let trains = WeightedGraph(edges: timetable.map { ($0.from, $0.to, $0.minutes) })
```

Read or change a value by naming its two endpoints. With a default, this totals repeated pairs into one edge each:

@Snippet(path: "Graphs/Snippets/CountTrips")

Among parallel edges, a pair of endpoints stands for the earliest one, and assigning `nil` removes them all. Use `edges(from:to:)` for each edge’s own descriptor.

## When records change

Use ``KeyedGraph`` when a name or ID stays the same while the record changes. Each vertex and edge has a value. Use `Void` and `()` when you need only identity. Each parallel edge has a distinct descriptor.

@Snippet(path: "Graphs/Snippets/ModuleDependencies")

Updating a record preserves its edges. Assigning `nil` to a key removes the vertex and its incident edges. `GraphFormatter` saves and restores the keys and records, as described in <doc:PropertiesAndPropertyMaps#Saving-Keys-and-Stored-Values>. Incoming edges are indexed. Use `.value(\.minutes)` to read a field of an edge record. For signed data, see <doc:PropertiesAndPropertyMaps>.

## When the graph owns the identifiers

Use ``AdjacencyList`` when the library should allocate descriptors. Store them with your application records. Keep descriptors with the graph that created them.

Run `swift run ParallelFlights` to compare two flights with one direct route. An adjacency list keeps both departures. An adjacency matrix records whether that route exists.

@Snippet(path: "Graphs/Snippets/ParallelFlights")

The default list caches incoming and outgoing edges and stores typed properties. Use <doc:PropertiesAndPropertyMaps> to attach data. The configurable ``StorageBackedAdjacencyList`` lets you change the storage while retaining the same graph operations. See <doc:ChoosingStorageBackend>.

The list, inline and keyed representations take O(V + E) storage. For a dense graph, ``AdjacencyMatrix`` takes O(V²) space and provides expected constant-time edge lookup. Adding a second edge for the same ordered pair returns the original descriptor. Converting a list to a matrix can therefore collapse parallel edges. Build a dictionary from old vertex descriptors to new ones, then add edges through that dictionary and explicitly transfer any properties.

## When the graph is a rule

Use ``LazyIncidenceGraph`` when you can compute successors cheaply or the search space is too large to enumerate. Limit searches on an infinite space to reachable goals or a finite region.

@Snippet(path: "Graphs/Snippets/LazyTasks")

The Connectivity trait supplies topological sorting. Supply each vertex once, including isolated tasks. The view relies on you to provide a complete list.

For repeated searches, `memoized()` caches each row on first use. Use `memoized(capacity: 128)` to keep the 128 most recently accessed vertices. See <doc:ReusingResults> for caching search progress and complete routes. Copies share the cache. Use it in one execution context and call `invalidate()` when the neighbor rule changes. For a finite region, `snapshot(reachableFrom:)` captures the reachable outgoing incidences and endpoints as a directed graph. A graph with a vertex list also supports `snapshot()` for all components. Original descriptors can still index separate property maps.

## When the graph is large and does not change

With the Serialization trait, `packed()` copies a graph into a ``PackedGraph``, which works directly on its bytes. Build a road map once, ship the file with your app, and every launch opens it in a few milliseconds. JSON would have to be read in full first, and the whole graph would have to fit in memory.

@Snippet(path: "Graphs/Snippets/OpenMap")

A vertex is a position in the graph. Look one up with `vertex(for:)`, and get its key back with `key(of:)`. Algorithms work with the positions, so they are often faster than on the original graph. Edges have one value each: an integer, a floating-point number or an enum with an integer raw value. For an `AdjacencyList`, choose the key and the value with `packed(key:value:)`. Pass `.none` as the value to keep only the structure.

The bytes do not have to be in a file. ``PackedGraph/data`` returns them, and `PackedGraph(data)` creates a graph from any `Data`, such as a download or an entry of a database. A packed graph in memory takes much less space than the original. For a file, use `PackedGraph(contentsOf:)`, because it loads only the parts that an algorithm reads.

You cannot edit a packed graph. Change the original graph and pack it again. If you write it to the same file, a graph that is already open keeps its contents. When the bytes come from somewhere else, call `verify()` before you use them, because damage otherwise stops the program when an algorithm reaches it.

## Specialized representations

- **GridGraph trait.** ``GridGraph`` computes neighbors from coordinates. `GridGraph.cells(in: ["..#", ".", "#.."]) { $0 == "." }` excludes walls and missing cells in short rows. Compute nonuniform costs with an edge cost closure.
- **BipartiteGraph trait.** ``BipartiteAdjacencyList`` rejects edges within the same partition. When you already have a graph, `bipartiteView()` validates it and preserves descriptors. The Optimization trait adds matching to either representation.
- **GraphFamilies trait.** `CompleteGraph(count: 5)` generates every ordered pair of distinct vertices. `CompleteGraph(m: 3, n: 3)` generates the nine left-to-right edges of K₃,₃. Use `CompleteBipartiteGraph(m: 3, n: 3)` for declared partitions and O(1) storage. Both generate edges on demand.

## See Also

- <doc:GraphConcepts>
- <doc:AlgorithmsCatalog>
- <doc:Architecture>
