# Graph Concepts

Understand the fundamental concepts of graph theory and how they're represented in Swift Graphs.

## Overview

A **graph** is a mathematical structure used to model relationships between objects. Swift Graphs provides type-safe, protocol-oriented implementations of graph data structures and algorithms.

## What is a Graph?

A graph consists of two main components:

### Vertices (Nodes)

**Vertices** (also called **nodes** or **points**) represent entities in your domain:
- People in a social network
- Cities in a map
- Web pages on the internet
- States in a finite automaton

```swift
var graph = AdjacencyList()

// Add vertices
let alice = graph.addVertex()
let bob = graph.addVertex()
```

### Edges (Links)

**Edges** (also called **links**, **arcs**, or **connections**) represent relationships:
- Friendships between people
- Roads between cities
- Hyperlinks between pages
- Transitions between states

```swift
// Add an edge connecting two vertices
graph.addEdge(from: alice, to: bob)
```

## Directed vs. Undirected Graphs

For a single edge `A → B`, asking whether the network is connected and asking whether you can return from B to A give different answers.

| Question about A → B | Operation | Answer |
| --- | --- | --- |
| Can I travel from B to A? | `shortestPath(from: "B", to: "A")` | No |
| Can I inspect roads entering B? | `predecessors(of: "B")` on a bidirectional graph | A |
| Are A and B in the same weak component? | `isConnected()` | Yes |
| Can both reach each other by following the arrows? | `components.strong()` | Two components |
| Can I walk back along the same road? | `undirected().shortestPath(from: "B", to: "A")` | Yes |

@Snippet(path: "Graphs/Snippets/OneWayStreet")

### Choose the edge identity

Use one stored edge and `undirected()` for a single trail you can walk both ways. A loop contributes two incidences and one edge. Two separately stored services, A → B and B → A, remain **two** distinct edges in the undirected view. They can have different costs and form a two-edge cycle. Use `reversed()` to exchange the origin and destination of each service instead.

Two parallel roads let you travel out on one and back on the other. In an
``InlineGraph``, equal edge values share a descriptor. An undirected view uses
that descriptor as the key for both directions. Count the roads with
`edgeCount` and use `edgeIdentity(of:)` to look up a shared property.

For independent tolls, give each edge a unique identifier or use
``KeyedGraph``. The two bridges below have different keys even though
both charge the same toll.

@Snippet(path: "Graphs/Snippets/ParallelRoads")

### Choose the connectivity question

- **Directed reachability** follows outgoing edges from a specified start. `reachableVertices(from:)` includes the start.
- **Weak connectivity** ignores direction while grouping vertices. `isConnected()` considers the empty graph connected. `components.weak()` returns zero components for it.
- **Strong connectivity** groups vertices that can reach one another in both directions. On graphs with only outgoing edges, `components.strong()` uses Tarjan and lists each group after its successors. Choose `.kosaraju()` to list each group before its successors.

Both component queries use the Connectivity trait. Checking weak connectivity leaves subsequent route queries directed. A snapshot of an undirected view records each outgoing incidence as a separate directed edge. Run undirected cycle checks before taking the snapshot.

### Filtering and composing views

When you have a selection of descriptors, use `induced(by:)` for vertices,
`induced(byEdges:)` for edges and their endpoints, or `retainingEdges(_:)`
for a spanning subgraph. See <doc:Subgraphs> for how to retain isolates,
inspect the cut, and enumerate a finite region of a lazy graph.

A graph conforming to ``UndirectedIncidenceGraph`` gives both oriented incidences of an edge the same identity. Memoization, reversal and computed properties preserve that identity. Filter the directed base before calling `undirected()` to select the same roads in both directions. An edge predicate on an already oriented view can select a single direction. Algorithms then follow that view as a directed graph, because ``UndirectedIncidenceGraph/exposesBothIncidences`` is `false` for it.

A symmetric filter lists one representative per stored edge. When a filter keeps only one
direction of any pair, `edges()` lists every surviving direction, including both directions of
intact pairs. Use `filterVertices(where:)` to restrict the vertices of a symmetric graph.
It keeps both incidences together without scanning the graph, even on a lazy graph with
no vertex or edge list. The same holds when you pass `nil` for `includeEdge` in `filtered(includeVertex:includeEdge:)`.
An explicit edge predicate in `filtered(includeVertex:includeEdge:)` or
`filterEdges(where:)` can split a pair. These operations can inspect the whole
graph to check symmetry. Without either list they conservatively use directed semantics.

Filtered, reversed and undirected views expose the base properties of retained vertices and edges. A filter over a bidirectional graph also exposes incoming incidences, so you can reverse the filtered result.

### When a route changes what you can do

Imagine a hall with two doors. One leads to a key, the other to a locked exit.
Returning to the hall with the key changes where you can go. A search that remembers
only room names would skip that second visit.

@Snippet(path: "Graphs/Snippets/LockedDoor")

The two visits to Hall have different vertex descriptors. The first pairs
`"Hall"` with `false`, the second with `true`. BFS still finds a route with
the fewest steps. Use `until:` when any arrival state will do, or pass an exact
destination such as `to: .init(vertex: "Exit", state: true)`.

State expansion uses the **DerivedGraphs** trait, which is enabled by default.
``StateExpandedGraphView`` reads outgoing edges on demand. The transition receives
the current state and an original edge. Return one next state to allow the step,
or `nil` to skip it. The initial state applies at the start, before any edge is taken.
Include everything that can change future choices in the state and keep the rule
stable across calls. To avoid recomputing transitions across queries, use
`maze.memoized()` to cache rows by both location and state. Looking up an edge
stops at the first matching step. Traversing the same cached row later reuses
those steps and continues from there. If several states share a location whose
original edges can be read only once, memoize the base graph before expanding it.

When expanding a reversed graph, use `reversed.destination(of: edge)` in the
transition. The original edge descriptor still describes its stored direction.
On an undirected graph, the transition can allow a step in one direction and
reject the return trip.

Read `route.vertices.map(\.vertex)` for the original locations and
`route.edges.map(\.edge)` for the original edges. Each step stores its expanded
`source` and `destination`. Dijkstra and A* can read stored edge values with
`.value`, read properties with `.property`, or reuse a cost with
`view.costFromBase(cost)`. For a state-dependent price, use `.edge { step in … }`
and inspect `step.source.state` or `step.destination.state`.

The view provides outgoing incidences even on a base graph with no vertex list.
It cannot infer all possible states or invert a transition. A state that counts
every step can turn a finite cycle into an infinite search. Use a finite state
such as parity when that captures the rule, or bound the search with
`.bfs().withinHops(limit)`.

## Graph Terminology

### Neighbors and Adjacency

Two vertices are **adjacent** (neighbors) if they're connected by an edge:

```swift
// Find neighbors of a vertex
for neighbor in graph.successors(of: alice) {
    print("Alice is connected to \(neighbor)")
}
```

### Degree

The **degree** of a vertex is the number of edges connected to it:

```swift
let degree = graph.outDegree(of: alice)
print("Alice has \(degree) outgoing connections")
```

For directed graphs:
- **Out-degree**: Number of edges leaving the vertex
- **In-degree**: Number of edges entering the vertex

```swift
let outDegree = graph.outDegree(of: alice)
let inDegree = graph.inDegree(of: alice)
let totalDegree = graph.degree(of: alice)  // in + out
```

### Paths

A **path** is a sequence of edges connecting vertices:

```
A → B → C → D
```

```swift
// Find shortest path
if let path = graph.shortestPath(from: a, to: d, using: .dijkstra(weight: .unit)) {
    print("Path length: \(path.edges.count)")
    print("Vertices:", path.vertices)
}
```

### Check external vertex IDs

A point search starts at the vertex you supply. If the endpoints are equal,
a search can find a zero-edge path before it reads a single outgoing edge.
A path, distance or path count therefore cannot tell you whether the graph
lists that vertex.

For a finite graph, check both IDs against the graph or filtered view you
will search. Use `contains(vertex:)` for a single request when membership
is cheap. If each check scans the vertex list, build a `vertexIndex()` once
and reuse it across requests.

```swift
let roads = InlineGraph(vertices: ["Island", "A", "B"]) { city in
    city == "A" ? ["B"] : []
}
let index = roads.vertexIndex()

func stops(from origin: String, to destination: String) -> [String]? {
    guard index[origin] != nil, index[destination] != nil else { return nil }
    return roads.shortestPath(from: origin, to: destination)?.vertices
}

let local = stops(from: "Island", to: "Island") // ["Island"]
let missing = stops(from: "Unknown", to: "Unknown") // nil
```

The index takes expected O(V) time and space. Rebuild it when membership
changes, including changes to a filter. If the vertex listing is single-pass,
take a `snapshot()` first and use it for both indexing and searching.

An implicit graph can generate neighbors without listing its vertices.
Choose a starting vertex in the domain of the neighbor function. Here any
integer is a valid seed, and the search needs only the next two steps.

```swift
let successors = LazyIncidenceGraph { (n: Int) in
    n < Int.max ? [n + 1] : []
}
let path = successors.shortestPath(from: 4, to: 6) // 4 → 5 → 6
```

### Cycles

A **cycle** is a path that starts and ends at the same vertex:

```
A → B → C → A
```

```swift
// Check if graph has cycles
let hasCycle = graph.isCyclic()
```

### Weighted Graphs

Graphs can have **weights** (costs, distances) on edges:

```swift
graph.addEdge(from: sanFrancisco, to: losAngeles) {
    $0.weight = 383.0  // miles
}
```

## Descriptors: References to Graph Elements

Swift Graphs uses **descriptors** as opaque identifiers for vertices and edges:

### Vertex Descriptors

A `VertexDescriptor` is a type-safe reference to a vertex:

```swift
// alice is a VertexDescriptor
let alice = graph.addVertex()

// Use the descriptor to reference the vertex
print(graph[alice].label)  // Access properties
```

**Key Points:**
- Descriptors are lightweight (often just integers)
- They're specific to a particular graph
- Don't mix descriptors from different graphs!

### Edge Descriptors

An `EdgeDescriptor` references an edge:

```swift
// edge is an EdgeDescriptor
let edge = graph.addEdge(from: alice, to: bob)!

// Use the descriptor
let source = graph.source(of: edge)
let destination = graph.destination(of: edge)
print(graph[edge].weight)
```

## Graph Protocols in Swift Graphs

Swift Graphs defines graph capabilities as protocols. Each protocol represents a specific feature:

### Base Protocol: `Graph`

The foundational protocol that all graphs conform to:

```swift
protocol Graph {
    associatedtype VertexDescriptor
    associatedtype EdgeDescriptor
}
```

Every graph has vertex and edge descriptor types, but no required operations yet.

### Incidence and enumeration

Start with the operations your representation can supply. A graph can enumerate
vertices without listing edges, and an algorithm can follow outgoing edges
without enumerating either list.

| Protocol | Supply | Count requirement |
| --- | --- | --- |
| ``IncidenceGraph`` | `outgoingEdges(of:)`, `source(of:)` and `destination(of:)` | `outDegree(of:)` |
| ``BidirectionalGraph`` | All of ``IncidenceGraph`` plus `incomingEdges(of:)` | `inDegree(of:)` and `degree(of:)` |
| ``VertexListGraph`` | `vertices()`, including isolates | `vertexCount` |
| ``EdgeListGraph`` | `edges()`, including parallel edges | `edgeCount` |

If a row or list returns a `Collection`, its `count` supplies the corresponding
degree or count by default. For example, a graph backed by an array of outgoing
rows can implement just three methods.

```swift
struct Routes: IncidenceGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = (from: Int, to: Int)

    let rows: [[EdgeDescriptor]]

    func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] { rows[vertex] }
    func source(of edge: EdgeDescriptor) -> Int? { edge.from }
    func destination(of edge: EdgeDescriptor) -> Int? { edge.to }
}
```

Supply your own count when constructing the collection is expensive or when
you return only a `Sequence`. A single-pass sequence can be consumed by counting.
With `Equatable` vertices, a graph that lists them also answers `contains(vertex:)`.
With `Equatable` edge descriptors, a graph that lists edges answers `contains(edge:)`.
Use it to check a particular parallel service. On a symmetric undirected graph,
either direction identifies the same edge. If a filter separates the directions,
only the retained incidence matches.
The default `degree(of:)` sums both directions on directed graphs and counts
outgoing incidences once on symmetric undirected graphs.

A complement can answer incoming queries even if its base only lists vertices
and looks up individual edges. For example, with the **DerivedGraphs** trait,
`blocked.complement().predecessors(of: port)` lists each other vertex without
a blocked route to the port. It checks at most one edge per distinct candidate
and skips the port itself. Use `blocked.complement().reversed()` to continue
the search backward.

### `AdjacencyGraph`: Direct Neighbor Access

Call `adjacentVertices(of:)` to read neighbors directly.

Adjacency follows the direction of the edges in every representation. The result
lists the destination of each outgoing edge, so a single road from A to B lists B
for A and nothing for B. Parallel edges list their destination once each. In an
undirected view each edge leaves both endpoints, and each lists the other.
Use `predecessors(of:)` for the sources of incoming edges.

A function that takes an `AdjacencyGraph` can read filtered, induced,
edge-selected, reversed, undirected, ordered and mirrored views. Each view
derives neighbors from its own incidences, even when the underlying graph
provides no direct neighbor query. For example,
`roads.reversed().filterVertices { $0 != "Detour" }.adjacentVertices(of: "Port")`
lists the cities with a direct route into Port, excluding Detour.
A city with two such routes appears twice.

Indexed trees, forests and minimum spanning results supply their own adjacency
even if the original graph only supplies incidences. In a rooted tree,
`adjacentVertices(of:)` lists the children. In an undirected tree it lists every
neighbor joined by a tree edge. An isolated vertex has no neighbors.

Use `weakNeighbors(of:)` on a bidirectional graph for distinct neighbors in both
directions, with successors first. On a graph with a vertex list, `weakNeighborIndex()`
indexes every vertex, including isolated vertices, in one scan. It orders neighbors by
first encounter in the scan. Use the incidence sequences to count parallel edges.

The **DerivedGraphs** trait also gives this interface to complements, graph
products and state-expanded views. A neighbor in a product is a pair of vertices.
In an expanded view it includes the state after the move. Reading just the first
available move stops before evaluating later transitions.

```swift
let rooms = InlineGraph(edges: [("Hall", "Exit"), ("Hall", "Library")])
let maze = rooms.expanded(initialState: false) { hasKey, step in
    if step.destination == "Exit" && !hasKey { return nil }
    return hasKey || step.destination == "Library"
}
let options = maze.adjacentVertices(of: maze.start(at: "Hall"))
let first = options.prefix(1).map(\.vertex)  // ["Library"]
```

### Mutation and properties

Use ``VertexMutableGraph`` to add or remove vertices, ``EdgeMutableGraph``
to add or remove edges, and ``MutableGraph`` for both. Insertion can fail,
so unwrap the returned edge before using it.

For the single value stored on a vertex or edge of a ``KeyedGraph``, use
``VertexValuedGraph`` or ``EdgeValuedGraph``. For example, a departures board
can list the names of the stations in a view without knowing its base graph.

```swift
func names<G: VertexValuedGraph & VertexListGraph>(_ graph: G) -> [String]
where G.VertexPayload == String {
    graph.vertices().map(graph.storedValue(of:))
}

var stations = KeyedGraph<Int, String, UInt>()
stations[1] = "Central"
stations[2] = "Harbor"
stations[3] = "Museum"
stations.addEdge(from: 1, to: 2, value: 7)
let open = stations.filterVertices { $0 != 3 }.reversed()
print(names(open))  // ["Central", "Harbor"]
```

Use `storedValue(of:)` with a vertex that belongs to the graph. It returns
the stored value directly, even when the value is itself optional. For an
arbitrary key, use `stations[key]` to check whether the station exists.

Read vertex and edge properties through the two subscripts of ``PropertyGraph``.
If you only read one kind of property, require just ``VertexPropertyGraph`` or
``EdgePropertyGraph``. See <doc:ProtocolOrientedDesign> for the corresponding
write capabilities and <doc:PropertiesAndPropertyMaps> for examples.

### Bipartite graphs and matching

When an existing graph represents eligibility between two sets, `bipartiteView()` validates the partition in either edge direction. Matching returns the original descriptors, so callers can use them with the original graph and its property maps.

```swift
let eligibility = InlineGraph(edges: [("Ana", "Morning"), ("Bo", "Morning"), ("Bo", "Evening")])
if let assignments = eligibility.bipartiteView() {
    let shifts = assignments.maximumMatching() // Requires the Optimization trait.
    print(shifts.partner(of: "Ana")) // Optional("Morning")
}
```

If your graph already conforms to `BipartiteGraph` and `IncidenceGraph`, call `maximumMatching()` directly. Hopcroft–Karp and Hungarian read each partition once, including isolated vertices. You can supply single-pass sequences. Use fresh inputs for a second solve or a separate verification.

The default BFS and `eligibility.bipartiteView(using: .dfs())` start each weak component with its first vertex on the left. A self-loop or odd cycle makes the view initializer return `nil`.

If you know each person’s role, assign sides explicitly. The closure runs once per vertex, including isolated vertices. The view rejects an edge between vertices on the same side, regardless of direction. Rebuild the view after changing topology through a shared reference.

```swift
let workers: Set = ["Ana", "Bo"]
let assignments = eligibility.bipartiteView { workers.contains($0) ? .left : .right }
```

Once you have declared the two sides, adding computed vertex or edge properties,
validating a topological order with `acyclicView()`, or calling `undirected()`
preserves them. For example, an isolated shift stays on the right when you
add a computed cost before matching. Calling `bipartiteView()` again would
assign the isolated shift to the left.

## When to Use Which Protocol?

Read across to see which information a query can get from a representation. **Incoming** means that the graph indexes incoming edges or computes them on demand. A bidirectional graph can still represent one-way streets.

| Representation | Outgoing edges | All vertices | All edges | Incoming edges | Required trait |
| --- | --- | --- | --- | --- | --- |
| `LazyIncidenceGraph` | Yes | No | No | No | Core |
| `lazy.withVertices(…)` | Yes | Yes | No | No | Core |
| `InlineGraph` | Yes | Yes | Yes | No | Core |
| `IncidenceSnapshot` | Yes | Yes | Yes | No | Core |
| `KeyedGraph` | Yes | Yes | Yes | Yes | Core |
| `AdjacencyList` | Yes | Yes | Yes | Yes | Core |
| `AdjacencyMatrix` | Yes | Yes | Yes | Yes | Core |
| `GridGraph` | Yes | Yes | Yes | Yes | GridGraph |
| `BipartiteAdjacencyList` | Yes | Yes | Yes | Yes | BipartiteGraph |
| `CompleteGraph` and `CompleteBipartiteGraph` | Yes | Yes | Yes | Yes | GraphFamilies |

For the built-in operations below, start with ``IncidenceGraph`` for outgoing edges and hashable vertex descriptors. Each row lists the extra capabilities needed by that specific spelling. Other strategies and caller-owned maps can have different constraints.

| Question or operation | Additional capability | Trait |
| --- | --- | --- |
| Explore from a start, count hops, find a fewest-edge path | None | Core |
| Find a route from several starts with `fromAnyOf(starts).shortestPath(to: stop)` | None | Core |
| Find the center with `distanceMetrics.eccentricities(using: .bfs()).center` | `VertexListGraph` | Analysis |
| Compute `flow(from: source, to: sink).maximum(capacity: .unit)` | `VertexListGraph` and hashable edge descriptors | Optimization |
| Minimize nonnegative cost with Dijkstra or A* | None | Pathfinding |
| Check weak connectivity with `isConnected()` | `VertexListGraph` | Core |
| Get components, sort dependencies or call `components.strong()` | `VertexListGraph` | Connectivity |
| Call `components.strong(using: .kosaraju())` | `VertexListGraph` | Connectivity |
| Search backward with `reversed()` | `BidirectionalGraph` | Core |
| Traverse an edge both ways with `undirected()` | `BidirectionalGraph` and hashable edges | Core |
| Use bidirectional Dijkstra | `BidirectionalGraph` | Pathfinding |
| Prepare a contraction hierarchy for repeated queries | `VertexListGraph` | Pathfinding |
| Handle negative costs with Bellman–Ford | `VertexListGraph` | Pathfinding |
| Compare two graphs with `isIsomorphic(to:)` or `findIsomorphism(to:)` | `VertexListGraph` | Isomorphism |
| Decide planarity with `isPlanar()`, `.leftRight()` or `.eulerFormula()` | `EdgeListGraph` | Planarity |
| Check the planar edge bound | `VertexListGraph` and `EdgeListGraph` | Planarity |
| Find a planar embedding, a nonplanarity certificate or a straight-line drawing | `VertexListGraph` | Planarity |
| Find disjoint pairs with Edmonds' blossom | `VertexListGraph` | Optimization |
| Match two partitions with Hopcroft–Karp or Hungarian | `VertexListGraph` and `BipartiteGraph` | Optimization |

Core operations require no optional traits. The default installation also includes Pathfinding, Connectivity, Planarity and DerivedGraphs. A cost can come from an edge, a map or a closure. Only the property reader requires ``EdgePropertyGraph``.

### Name the vertices in a signature

Every graph protocol takes the types of its vertices and edges in angle brackets, so a function can accept any representation with the vertices it needs:

```swift
func placeNames(_ roads: some VertexListGraph<String, SimpleEdge<String>>) -> [String] {
    roads.vertices().sorted()
}
```

Use a generic parameter with a `where` clause if only the vertices matter, such as `<G: VertexListGraph>(_ roads: G) where G.VertexDescriptor == String`.

### Focus code completion in a helper

A dispatcher needs to know which station can reach a stop in the fewest
rides. Following outgoing edges is enough. The helper works even when the
timetable loads connections on demand and has no list of all stops.

```swift
import Graphs

func departure<G: IncidenceGraph>(
    in graph: G, from stations: [G.VertexDescriptor], to stop: G.VertexDescriptor
) -> G.VertexDescriptor? where G.VertexDescriptor: Hashable {
    graph.fromAnyOf(stations).shortestPath(to: stop)?.source
}

let trains = InlineGraph(edges: [("West", "Park"), ("Park", "School"), ("East", "School")])
let station = departure(in: trains, from: ["West", "East"], to: "School")
precondition(station == "East")
```

Inside `departure`, Swift offers operations that the constraints on `G`
support. For one departure, call `graph.shortestPath(from:to:)` directly.
For several, type `graph.fromAnyOf(stations).` to see the operations that
accept multiple starting vertices.

For connected components, `graph.components.` offers `weak(using:)` and
`strong(using:)` in this helper. A custom strategy can supply its own vertex
domain. With ``VertexListGraph`` and Connectivity, you can also call `weak()`
or `strong()`. To take a prefix of matching groups, use
`graph.lazy.components.weak()` or `graph.lazy.components.strong()`.
See <doc:LazyQueries> for strategy choices and component order.

A vertex list also makes `graph.allPairs` available. Use
`shortestPaths(repeating: .bfs())` there to save a table of hop counts and
predecessors. For just the costs, `distanceRows(using: .bfs())` starts each
search as you request the next source.

Even with all traits enabled, `distanceMetrics` needs a list of vertices
to account for unreachable stops. Add ``VertexListGraph`` when you need
that information. For `flow(from:to:)`, the network also needs hashable
edge descriptors. A separate edge list is optional.

### When a call is unavailable

A graph of dependencies can compute outgoing edges without knowing every task. Supply the finite vertex list once to sort dependencies, find components or run Bellman–Ford. Include isolated tasks as well as both ends of each dependency.

@Snippet(path: "Graphs/Snippets/ListDependencies")

An `InlineGraph` can also use Tarjan directly. If you need `reversed()` or `undirected()`, choose a keyed graph or adjacency list when constructing the network, or index the finished one with `trains.indexingIncomingEdges().undirected()`. A snapshot provides enumeration and retains outgoing direction. Filtering preserves vertex lists, edge lists and incoming access when the base supplies them. A Cartesian product needs incoming access in both factors to provide it on the product.

When the compiler names a missing trait, add it to the package dependency. When it names a missing protocol, look at the graph type and the selected strategy. See <doc:Architecture> for installation options.

## Graph Representations

Swift Graphs provides multiple implementations:

### `AdjacencyList`

- **Best for:** Sparse graphs (few edges relative to vertices)
- **Space:** O(V + E)
- **Edge lookup:** O(degree)
- **Use case:** Social networks, road maps, most general-purpose graphs

### `AdjacencyMatrix`

- **Best for:** Dense graphs (many edges)
- **Space:** O(V²)
- **Edge lookup:** O(1)
- **Use case:** Complete graphs, dense connectivity

### Specialized Types

- **`GridGraph`** - 2D spatial grids
- **`BipartiteAdjacencyList`** - Two-colored graphs
- **`LazyIncidenceGraph`** - Computed on-demand

See <doc:ChoosingGraphType> for detailed comparison.

## Special Graph Types

### Trees

A ``Tree`` is a connected, nonempty ``Forest``. An undirected spanning
tree needs no distinguished vertex. A finite tree has V − 1 edges and
exactly one simple path between any two vertices when direction is ignored.

A ``RootedTree`` refines both ``Tree`` and ``RootedForest``. It has a root
and exactly one parent for every other vertex. Its edges point away from
the root. Use `children(of:)` to visit immediate children and `isLeaf(_:)`
to identify vertices with none. A rooted tree may generate children on
demand without listing all vertices. A rooted forest that also conforms
to ``BidirectionalGraph`` provides `parent(of:)` for walking toward a root.

With a vertex list and outgoing rows, `rooted(at:)` checks the whole graph
and `rootedForest()` keeps all components. A graph with both incidences of
each undirected edge can also use `tree()` and `forest()`. The resulting
indexes supply edge lists even when the original graph only supplies rows.

The Boolean query `isTree()` has its own conventions. It accepts an empty
graph and checks outward orientation on directed inputs. For example, a
reversed branching hierarchy still has the shape of a tree, but it fails
that orientation check.

### Forests and roots

A ``Forest`` has no cycles when you ignore the orientation of its links.
It can have zero or more components. With vertex and edge lists, `treeCount`
uses V − E and counts every isolate. A directed acyclic graph can still
contain a diamond, so acyclicity in the directed sense alone is insufficient.

| Capability | What it guarantees | What you can ask |
| --- | --- | --- |
| ``Forest`` | Each component has a unique undirected path between any two vertices | Count trees when both lists are available |
| ``Tree`` | One nonempty connected component | Rely on a unique undirected path between any two vertices |
| ``RootedForest`` | Edges point out from one root per component | Visit children, walk parents with incoming edges, fold subtrees in a supplied order |
| ``RootedTree`` | Exactly one component with a designated root | Read the root directly, index a finite prefix |

Cutting links in a rooted tree leaves a rooted forest. Even a vertex whose
parent disappeared can keep all of its children. The filtered graph keeps
the base topological order restricted to the surviving vertices.

```swift
let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
let forest = tree.filterEdges { $0.destination != 2 }
print(Array(forest.roots()))  // [1, 2]
print(forest.heights()[2]!)  // 1
let index = forest.ancestorIndex()
print(index.lowestCommonAncestor(of: 4, and: 5)!)  // 2
print(index.distance(from: 4, to: 6) as Any)  // nil
```

With a vertex list and incoming edges, `roots()` finds the vertices with no
parent. With a topological order, `ancestorIndex()` handles all components
in one pass over the edges. Queries between different trees return nil.
Use `rootedForest()` to index the whole forest and access individual components through `trees`.
On an indexed rooted forest, `roots()` reads one saved root per component in
component order. On an indexed rooted tree or subtree it visits just its root.
A filtered forest checks the surviving links because cutting a link can create a new root.

Caching adjacency rows, computing properties, ordering incidences and
validating a bipartition preserve connectivity, roots and any supplied
topological order. Validating a DAG also preserves a tree and its root.
Reversing a branching hierarchy can give a vertex several incoming edges.
The reversed graph remains a ``Tree`` because reversing the links keeps
it connected. A filtered hierarchy only promises ``RootedForest`` because
removing a link can split the tree.

```swift
let binary = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.memoized()
let levels = binary.indexed(throughDepth: 3)
let descending = levels.orderingOutgoingEdges { $0.destination > $1.destination }
print(Array(descending.children(of: 1)))  // [3, 2]
print(descending.heights()[descending.root]!)  // 3
```

Here the child order changes while the base topological order stays valid.
The subtree fold combines children in the new order. Call `descending.indexed()`
if the index itself should follow that preorder.

### Directed Acyclic Graphs (DAGs)

A ``DirectedAcyclicGraph`` guarantees that no path of positive length returns
to its starting vertex. Use ``TopologicallyOrderedGraph`` when a computation
needs to process every vertex after its predecessors. Its reusable order can
differ from the sequence returned by `vertices()`.

For an arbitrary directed graph, `acyclicView()` uses Kahn's algorithm with the
Connectivity trait. It returns nil for a cycle or an interrupted sort.
Use `topologicalSort()` instead when you need the cycle witness.

```swift
let edges = WeightedGraph<String, Int> {
    ("A", "B", 2)
    ("B", "C", 3)
}
if let dag = edges.acyclicView() {
    print(dag.topologicalOrder)                    // ["A", "B", "C"]
    let reduced = dag.filterVertices { $0 != "B" }
    print(Array(reduced.reversed().topologicalOrder))  // ["C", "A"]
}
```

A ``DAGView`` retains the base graph and validates the complete order once.
A custom sort passed to `acyclicView(using:)` works with Core alone. Validation
checks the listed vertices and every outgoing edge. Reversing a view reverses
its order, and filtering only omits hidden vertices. Neither operation repeats
the sort. Keep shared topology and predicates stable for the lifetime of the view.
An order remains valid after edge removal, but earliest generations and distances
can change.

See <doc:DirectedAcyclicGraphs> for a worked example with forward and backward passes.

### Bipartite Graphs

Vertices can be divided into two disjoint sets:
- Every edge connects vertices from different sets
- Important for matching problems

```swift
if let pairs = graph.bipartiteView() {
    print(Array(pairs.leftPartition()))
    print(Array(pairs.rightPartition()))
}
```

### Complete Graphs

For the GraphFamilies trait, `CompleteGraph(vertexCount: 5)` produces K₅ with 20 directed edges. Keep one orientation per pair before calling `undirected()` to obtain the 10 edges of simple undirected K₅. In contrast, `CompleteGraph(leftCount: 3, rightCount: 3)` already emits just one edge per cross-partition pair.

The nine graph families let you pass an edge listing, an incoming or outgoing
row, or a sequence of adjacent vertices to a worker task. For `CompleteGraph`,
the vertex type must be `Sendable`. Each copy of an iterator resumes at its
saved position, so a worker can take over a partially read row without
materializing the remaining edges.

## Properties and Property Maps

Swift Graphs separates **structure** (topology) from **data** (properties):

```swift
// Structure: Add vertices and edges
let v1 = graph.addVertex()
let v2 = graph.addVertex()
graph.addEdge(from: v1, to: v2)

// Data: Attach properties
graph[v1].label = "Vertex 1"
graph[v2].label = "Vertex 2"
```

See <doc:PropertiesAndPropertyMaps> for details.

## Graph Patterns in Practice

### Social Network

```swift
var social = AdjacencyList()
let alice = social.addVertex { $0.label = "Alice" }
let bob = social.addVertex { $0.label = "Bob" }
social.addEdge(from: alice, to: bob)  // Alice follows Bob
```

### Road Network

```swift
var roads = AdjacencyList()
let sf = roads.addVertex { $0.label = "San Francisco" }
let la = roads.addVertex { $0.label = "Los Angeles" }
roads.addEdge(from: sf, to: la) { $0.weight = 383.0 }
```

### Dependency Graph

```swift
var dependencies = AdjacencyList()
let taskA = dependencies.addVertex { $0.label = "Task A" }
let taskB = dependencies.addVertex { $0.label = "Task B" }
dependencies.addEdge(from: taskA, to: taskB)  // B depends on A
```

## Next Steps

Now that you understand graph concepts:

- <doc:ProtocolOrientedDesign>
- <doc:ChoosingGraphType>
- <doc:AlgorithmInterfaces>

## See Also

- <doc:ProtocolOrientedDesign>
- <doc:ChoosingGraphType>
- <doc:Architecture>
- ``Graph``
- ``IncidenceGraph``
- ``VertexListGraph``

