# Migrating graph queries and strategies

Start with the version you use now and apply the updates for each later version.

## Update from 0.14

### Report the outcome of a saved search

When writing a strategy, pass `status: .complete`, `status: .incomplete` or `status: .negativeCycle` to `SingleSourceShortestPaths`. The initializers with separate flags still accept earlier calls. Use `row.status == .complete` to require a valid finished result. Keep `row.isComplete` only when asking whether the search finished, including when it detected a negative cycle.

### Distinguish weak connectivity from directed reachability

Keep `graph.isConnected()` for weak connectivity. Write `graph.canReachAll(from: root)` for `graph.isConnected(using: .bfs().startingAt(root))`. For `.traversing(using: traversal, startingVertex: root)`, pass the traversal directly to `graph.canReachAll(from: root, using: traversal)`. Both earlier forms still work.

### Check a tree from outgoing rows

Keep existing calls to `isTree()` and `isTree(using:)`. The built-in checks need all vertices and outgoing rows. With a custom strategy, the graph only needs to supply outgoing edges and hashable vertices. If a generic helper reads `edges()` or `edgeCount` through a `TreePropertyAlgorithm` named `A`, add `where A.Graph: EdgeListGraph` to that helper.

### Draw a graph from outgoing rows

Keep existing calls to `isPlanar()`, `planarEmbedding()` and `planarDrawing()`. The direct decision uses an edge list. Embedding and drawing need a vertex list and outgoing edges. When a generic helper reads `edges()` or `edgeCount` through a `PlanarEmbeddingAlgorithm` or `PlanarDrawingAlgorithm` named `A`, add `where A.Graph: EdgeListGraph` to the helper.

### Compare graphs from outgoing rows

Keep existing calls to `isIsomorphic(to:)` and `findIsomorphism(to:)`. Each graph needs a list of its vertices and their outgoing edges. A helper that uses the separate edge list through an `IsomorphismAlgorithm` now needs to state that requirement.

```swift
func edgeCount<A: IsomorphismAlgorithm>(for _: A.Type, in graph: A.Graph) -> Int
where A.Graph: EdgeListGraph {
    graph.edgeCount
}
```

### Solve a bipartite matching

Keep existing calls to `maximumMatching()` and `maximumMatching(using:)`. With Optimization enabled, both work on `G: BipartiteGraph & IncidenceGraph`. If a helper takes `A: MatchingAlgorithm` and also calls `vertices()` or reads `vertexCount`, add `where A.Graph: VertexListGraph`. For a single pass in partition order, `allVertices()` is available on every bipartite graph.

Hopcroft–Karp and Hungarian now read outgoing edges in left then right partition order. When that differs from the old vertex listing, event order and the chosen edges among equally good matchings can change. If you need a specific preference, supply costs or scores to Hungarian.

### Check a bipartition or an odd cycle

Replace `graph.verifyBipartition(left: a, right: b)` with `graph.verify(bipartition: (left: a, right: b))`. When you already have the pair returned by `bipartition()`, pass it directly. Each side can still be a different sequence type.

```swift
let original = InlineGraph(edges: [(0, 1), (2, 1)])
let updated = InlineGraph(edges: [(0, 1), (2, 1), (1, 0)])
if let sides = original.bipartition() {
    try updated.verify(bipartition: sides)
}
```

Replace `graph.verifyOddCycle(cycle)` with `graph.verify(oddCycle: cycle)`. A stored reference to `graph.verifyBipartition(left:right:)` now takes one pair. Use `graph.verify(oddCycle:)` to select the cycle check by name.

### Handle new verification failures

A saved route can fail with ``VerificationError/invalidPath`` even when a new search can still find a route. Handle the failures your caller can act on and rethrow the rest.

```swift
import Graphs

func recoveryAdvice(for error: VerificationError) throws -> String {
    switch error {
        case .invalidPath: return "Find another route."
        case .augmentingPath: return "Look for a larger matching."
        default: throw error
    }
}
```

A switch with a `default` branch needs no change. Compilers that support `@nonexhaustive` require a fallback even if you list every current case. Use `@unknown default` to get a warning when a new case needs review. Include a fallback on older compilers too so the same source works across toolchains.

### Reuse a saved vertex order

Existing calls to `tree()` and `makePredecessorGraph()` on bound paths keep working. If a row carries its own vertex order, a generic helper can drop the `VertexListGraph` constraint. The tree still needs equatable edge descriptors to distinguish parallel edges. Both projections return `nil` when neither the result nor the graph supplies an order.

### Pass an empty map to a distance strategy

A direct strategy call such as `bfs.shortestDistances(from: start, in: graph, storingIn: seed)`
now takes ownership of the empty map. Ordinary calls and saved method references keep their spelling.
If your helper declares `seed` as `borrowing`, pass `storingIn: copy seed`. Copying a class reference
still shares its storage.

To inspect whether a search finished, pass `storingIn: &distances` and check the returned Boolean.
Custom strategies only need to implement that in-place operation with its observation parameter.

### Tabulate a borrowed seed

`tabulating(_:_:)` now consumes its starting map so a fresh dense table can
reuse its buffer. Calls on ordinary local variables and parameters stay the
same. If your helper explicitly borrows a map, copy it at the call site.

```swift
import Graphs

func extend(_ seed: borrowing DictionaryPropertyMap<Int, Int>) -> DictionaryPropertyMap<Int, Int> {
    (copy seed).tabulating(1 ... 3) { step, read in read(step - 1) + 1 }
}
```

A copy follows the map's usual sharing rules. For a class, it still refers
to the same instance. Use `tabulate(_:_:)` to update an `inout` map directly.

### Check a saved bipartite matching

Keep existing calls to `matching.verify(in: jobs)`. A generic helper that only checks a matching can use `G: BipartiteGraph & IncidenceGraph` with `G.EdgeDescriptor: Equatable`. The two partitions supply all vertices, so `VertexListGraph` is optional. Include a shift identifier in equality when two offers between the same worker and job must stay distinct.

### Prepare a contraction hierarchy from outgoing edges

Keep existing calls to `contractionHierarchy(weight:)`, `prepare` and `restore`. A hierarchy now builds its own incoming index from a vertex list and outgoing edges. You can pass an `InlineGraph` or a lazy graph with `withVertices(_:)` directly.

A generic helper taking `ContractionHierarchy<G, UInt>` or `ContractionHierarchyShortestPath<G, UInt>` used to infer that `G` had incoming edges. If the helper also calls `inDegree(of:)` or `incomingEdges(of:)`, declare `G: BidirectionalGraph` explicitly. Helpers that only query the hierarchy need no change.

### Generate a scale-free graph with a mutable builder

Keep existing calls to `.barabasiAlbert(edgesPerVertex:)` and `randomScaleFreeGraph(vertexCount:edgesPerVertex:)`. A generic helper taking `BarabasiAlbert<G>` now needs an explicit `G: BidirectionalGraph` constraint if the helper itself reads incoming edges or total degrees.

Preferential attachment and its degree events count only successful edge insertions by the current call. If your graph adds extra edges implicitly or an observer changes the graph, these extra changes no longer affect the attachment weights or reported degrees.

### Select one component with Prim

Use `startingAt(_:)` to select the component containing the start vertex. The start picks the component and the tree remains unrooted.

| Before | Now |
| --- | --- |
| `.prim(startVertex: depot)` | `.prim().startingAt(depot)` |
| `.prim(weight: cost, startVertex: depot)` | `.prim(weight: cost).startingAt(depot)` |

Both forms work with `minimumSpanningTree(using:)` and `spanningTreeEdges(using:)`. For `minimumSpanningForest(using:)`, omit the start to span every component.

If you saved `Prim<Network, Int>.Component.prim` as a function, bind the cost once with `let from = Prim<Network, Int>(weight: .value).startingAt`. To keep both arguments, use `{ cost, start in Prim(weight: cost).startingAt(start) }` with the original function type.

### Choose a result for a custom single-source strategy

If your strategy conforms to both ``SingleSourceShortestPathAlgorithm`` and ``SingleSourceAllShortestPathsAlgorithm``, Swift can now infer ``ShortestPathsWithAllPredecessors`` for a previously ambiguous call to `shortestPaths(from:using:)`. Keep an explicit ``SingleSourceShortestPaths`` result type to save just one predecessor.

Built-in searches still save one predecessor by default. Append `recordingAllPredecessors()` to BFS or Dijkstra to keep ties.

### Handle custom arrowheads

In GraphsSwiftUI, `GraphArrowhead` is now a struct. Keep existing calls such as `.graphArrowhead(.diamond)`. Add a `default` branch to exhaustive switches so they can handle custom arrowheads. `GraphArrowhead.allCases` lists the built-in styles. Append your own static constants when building a picker.

### Select several starting vertices

Keep the starting vertices on the operation or select them once with ``IncidenceGraph/from(_:)`` or ``IncidenceGraph/fromAnyOf(_:)``. Both forms run the same search.

| Direct | Grouped |
| --- | --- |
| `graph.shortestPath(from: start, to: end)` | `graph.from(start).shortestPath(to: end)` |
| `graph.shortestPath(fromAnyOf: starts, to: end)` | `graph.fromAnyOf(starts).shortestPath(to: end)` |
| `graph.search(fromAnyOf: starts, using: strategy)` | `graph.fromAnyOf(starts).search(using: strategy)` |
| `graph.reachableVertices(fromAnyOf: starts)` | `graph.fromAnyOf(starts).reachableVertices()` |
| `graph.searchForest(fromAnyOf: starts, using: strategy)` | `graph.fromAnyOf(starts).searchForest(using: strategy)` |

Both styles also support distance queries. Each operation runs a fresh search. A query holds the source sequence. Use a collection when you plan to run several operations.

The in-place `shortestDistances(storingIn:using:)` writer returns a completion flag. Statements can ignore it. A saved method reference binds the sources and returns `Bool`. The direct method still accepts the sources and supports stored references returning `Void`.

```swift
let graph = InlineGraph(edges: [(0, 1), (2, 1)])
let write: ([Int], inout [Int: Int]) -> Void = { starts, distances in
    graph.fromAnyOf(starts).shortestDistances(storingIn: &distances.propertyMap, using: .bfs())
}
```

### Find the radius and diameter

With Analysis enabled, select ``IncidenceGraph/distanceMetrics`` before calling `eccentricity`, `eccentricities`, `radius` or `diameter`. Keep the same strategy or weight.

| 0.14 | Replacement |
| --- | --- |
| `graph.eccentricity(of: depot, using: .bfs())` | `graph.distanceMetrics.eccentricity(of: depot, using: .bfs())` |
| `graph.eccentricities(weight: .value)` | `graph.distanceMetrics.eccentricities(weight: .value)` |
| `graph.radius(using: .bfs())` | `graph.distanceMetrics.radius(using: .bfs())` |
| `graph.diameter(weight: .value)` | `graph.distanceMetrics.diameter(weight: .value)` |

Each call runs its own searches. To read both extrema, save the result of `graph.distanceMetrics.eccentricities(using: .bfs())` and read its `radius` and `diameter` properties. Keep using `tree.eccentricities()` for a tree and `table.eccentricities()` for a saved all-pairs table.

### Choose the source and sink for a flow

With Optimization enabled, select the endpoints once with ``IncidenceGraph/flow(from:to:)``. Each call on the query computes a new flow. You can compare strategies or try a different demand without changing the graph.

| 0.14 | Replacement |
| --- | --- |
| `pipes.maximumFlow(from: a, to: b, capacity: capacity)` | `pipes.flow(from: a, to: b).maximum(capacity: capacity)` |
| `pipes.maximumFlow(from: a, to: b, storingEdgeFlowsIn: &loads, using: strategy)` | `pipes.flow(from: a, to: b).maximum(storingEdgeFlowsIn: &loads, using: strategy)` |
| `pipes.minimumCostFlow(from: a, to: b, demand: 5, using: strategy)` | `pipes.flow(from: a, to: b).minimumCost(demand: 5, using: strategy)` |

Keep the same `capacity:`, `unitCost:`, `demand:` and `using:` arguments. The global `graph.minimumCut(weight:)` has no endpoints and keeps its spelling. Read the cut separating the selected endpoints from the maximum flow result's `minimumCut`. Custom strategies keep their method signatures.

Both flow strategy protocols now require a vertex list and outgoing rows with hashable descriptors. A helper generic over `A: MaximumFlowAlgorithm` or `A: MinimumCostFlowAlgorithm` that calls `graph.edges()` must add `where A.Graph: EdgeListGraph`. A helper that just solves the flow needs no additional constraint.

### Choose weak or strong components

Start with `graph.components`. For one edge A → B, `weak()` puts both vertices
in one group and `strong()` gives two groups. Keep using `graph.isConnected()`
to ask whether the whole graph is connected when ignoring edge direction.

| 0.14 | Replacement |
| --- | --- |
| `graph.connectedComponents()` | `graph.components.weak()` |
| `graph.stronglyConnectedComponents(using: .tarjan())` | `graph.components.strong(using: .tarjan())` |
| `graph.weakComponentSequence()` | `graph.components.weakSequence()` |
| `graph.strongComponentSequence()` | `graph.components.strongSequence()` |
| `graph.labelWeaklyConnectedComponents(storingIn: &labels)` | `graph.components.weak(storingLabelsIn: &labels)` |
| `graph.condensation()` | `graph.components.condensation()` |

Keep the same `using:` arguments and observers. Custom strategies keep their
existing protocol methods. The query stores the graph and runs each operation
independently. To reuse a saved strong partition, call
`result.condensation(in: graph)` as before.

### Choose a table or rows for all pairs

You can keep existing table and row queries or group them under `graph.allPairs`.

| Direct | Grouped |
| --- | --- |
| `graph.shortestPathsForAllPairs(using: .johnson(weight: cost))` | `graph.allPairs.shortestPaths(using: .johnson(weight: cost))` |
| `graph.shortestPathsForAllPairs(weight: cost)` | `graph.allPairs.shortestPaths(weight: cost)` |
| `graph.shortestPathsForAllPairs(using: search.allPairs())` | `graph.allPairs.shortestPaths(repeating: search)` |
| `graph.distanceRows(using: search)` | `graph.allPairs.distanceRows(using: search)` |
| `graph.shortestPathRows(using: search)` | `graph.allPairs.shortestPathRows(using: search)` |

Pass an existing all-pairs algorithm, including one built with `search.allPairs()`,
to `shortestPaths(using:)`. Use `repeating:` for a single-source strategy.
Rows still run on demand. A saved table stores all pairs, including entries
for unreachable destinations. A custom algorithm keeps its
`shortestPathsForAllPairs(in:observation:)` implementation.

### Name the computed property

Pass the property key directly. Different keys can store the same type of value, so the closure alone cannot tell Swift which key to use.

| 0.14 with a typed result | Replacement |
| --- | --- |
| `roads.withEdgeProperty { _, _ in 1 }` | `roads.withEdgeProperty(for: Toll.self) { _, _ in 1 }` |
| `roads.withVertexProperty { v, g in g.outDegree(of: v) }` | `roads.withVertexProperty(for: Departures.self) { v, g in g.outDegree(of: v) }` |

### Pass distance storage by reference

Direct multi-source calls still accept a seed map. To update a map in place, create an empty map before the query and pass it with `&`. A point query records discoveries until it reaches the destination. A row query writes the distances into the map. With an explicit strategy, its Boolean result indicates whether the row is complete.

| 0.14 | Replacement |
| --- | --- |
| `let hops = graph.unweightedDistances(from: a, storingIn: empty)` | `var hops = empty` then `graph.shortestDistances(from: a, storingIn: &hops)` |
| `graph.unweightedDistance(from: a, to: b, storingIn: scratch)` | `graph.shortestDistance(from: a, to: b, storingIn: &scratch)` |
| `let costs = graph.shortestDistances(fromAnyOf: starts, storingIn: empty, using: search)` | `var costs = empty` then `graph.fromAnyOf(starts).shortestDistances(storingIn: &costs, using: search)` |

For hashable vertices, omit `storingIn:` to get a dictionary of distances or a single distance without managing storage.

### Count hops with the shortest distance queries

With no strategy or weight, each edge counts as one step, even on a weighted graph. To minimize the sum of stored nonnegative weights, pass `weight: .value`. Existing `weight:` and `using:` calls keep their meaning. The direct multi-source `unweightedDistance` and `unweightedDistances` methods are deprecated. Replace just the method name, keeping the labels and any `storingIn:` argument.

| 0.14 | Replacement |
| --- | --- |
| `graph.unweightedDistance(from: a, to: b)` | `graph.shortestDistance(from: a, to: b)` |
| `graph.unweightedDistances(from: a)` | `graph.shortestDistances(from: a)` |
| `graph.unweightedDistance(fromAnyOf: starts, to: b)` | `graph.shortestDistance(fromAnyOf: starts, to: b)` |
| `graph.unweightedDistances(fromAnyOf: starts)` | `graph.shortestDistances(fromAnyOf: starts)` |

Use `graph.shortestDistance(fromAnyOf: starts, until: isGoal)` for the nearest match. This counts the same hops as `graph.fromAnyOf(starts).shortestDistance(until: isGoal)`. Keep `storingIn: &map` for caller-owned storage. The point query still stops at first discovery.

### Use one factory name per search strategy

Use the same short factory across searches, traversals, graph properties and path queries. Keep any arguments and modifiers. The concrete types `BreadthFirstSearch` and `DepthFirstSearch` are unchanged.

| 0.14 | Replacement |
| --- | --- |
| `.breadthFirst()` | `.bfs()` |
| `.depthFirst()` | `.dfs()` |
| `.depthFirst(order: .postorder)` | `.dfs(order: .postorder)` |
| `.depthFirst(maxLength: 3)` | `.dfs(maxLength: 3)` |

### Restore a matching from a sequence

`MatchingResult(matchingEdges:in:)` now accepts any sequence of edge descriptors. Keep array literals and typed references to the initializer. If the selection relied on Swift inferring an array type for `.init()`, use `[]`. For `.init(repeating: edge, count: n)`, write `Array(repeating: edge, count: n)`.

You can pass a lazy selection directly. The initializer stops at the first invalid pair. If you need to process every element even when a pair is invalid, materialize the selection first.

### Choose how many neighbors to read

An `AdjacencyGraph` now offers one result type for `adjacentVertices(of:)`.
A graph that uses the default array implementation keeps returning an array.
A graph that supplies another sequence, such as a lazy graph or a filtered view,
uses that sequence even in code that also requires `IncidenceGraph`.

If a type annotation used to select the array implementation, replace
`let stops: [Int] = graph.adjacentVertices(of: start)` with
`let stops = Array(graph.adjacentVertices(of: start))`. For a saved function
that returns an array, use `{ Array(graph.adjacentVertices(of: $0)) }`.

If you used `.first` on the implicit array, ask the sequence for one element
instead. This can stop before reading the rest of the row.

```swift
import Graphs

let graph = LazyIncidenceGraph(neighbors: { (stop: Int) in [stop + 1, stop + 2] })
var neighbors = graph.adjacentVertices(of: 0).makeIterator()
let first = neighbors.next()
precondition(first == 1)
```

As with other cancellable sequences, collect the row inside
`withTaskCancellation` and use the result only when the scope succeeds.

### Choose which descriptors to filter

`filtered(includeVertex:includeEdge:)` now requires both arguments on graphs
and filtered views. When both descriptors were integers, a call such as
`road.filtered { $0 == 0 }` could keep edge 0 in Swift 5 language mode and
vertex 0 in Swift 6. Choose the rule you intended.

| Previous call | Replacement |
| --- | --- |
| `road.filtered(includeVertex: open)` | `road.filterVertices(where: open)` |
| `road.filtered(includeEdge: allowed)` | `road.filterEdges(where: allowed)` for a nonoptional rule |
| `road.filtered(includeEdge: maybeAllowed)` | `road.filtered(includeVertex: { _ in true }, includeEdge: maybeAllowed)` |
| `road.filtered()` | Use `road` directly, or `road.filterVertices { _ in true }` if you need the view type. |

Calls that supply both arguments and saved references to the two-argument
method keep working. Passing `nil` for the edge rule keeps both directions
of a symmetric edge whenever both endpoints pass.

## Update from 0.13

### Choose a distance pass on a product

When both factors supply a topological order, all four products now conform to `TopologicallyOrderedGraph`. With Connectivity and Pathfinding enabled, `product.shortestDistances(from: start, weight: .unit)` can now produce the same deprecation warning as an ordered factor. Use `product.shortestDistances(from: start, using: .dijkstra(weight: .unit))` to keep the previous behavior. For a complete result or `nil`, use `product.checkedShortestDistances(from: start, weight: .unit)`.

### Read a stored edge value alongside named properties

In a helper constrained to both ``EdgePropertyGraph`` and ``EdgeValuedGraph``,
`let details = graph[edge]` now selects the named properties, as it does on
a concrete computed property view. Check these reads even if the code still
compiles. For example, a timetable can store the scheduled time and compute
a delayed arrival using the same property key.

If the helper equates `G.Payload` and `G.EdgeProperties`, a result type
annotation alone cannot distinguish the two reads. Both of these expressions
select the same data across versions.

- Read the stored value with `graph.costs(.value)[edge]`.
- Read a named property with `graph.edgeMap(of: Minutes.self)[edge]`.

Helpers requiring only ``EdgeValuedGraph`` can keep using `graph[edge]`.

### Keep both directions when filtering vertices

Use `filterVertices(where:)` for a vertex rule. On a symmetric undirected graph, selecting a retained edge now keeps both directions even without a vertex or edge list. An explicit `includeEdge: { _ in true }` still asks the view to check symmetry. Rebuild clients that save a reference to `filtered(includeVertex:includeEdge:)`. The second parameter now accepts an optional predicate.

### Create sparse maps for several properties

Omit `default:` to start with an empty property container. The map type,
descriptor keys and property defaults stay the same.

| Previous call | Replacement | Also works on 0.13 |
| --- | --- | --- |
| `graph.makeVertexPropertyMap()` | `graph.makeVertexMap()` | `graph.makeVertexMap(default: VertexPropertyValues())` |
| `graph.makeEdgePropertyMap()` | `graph.makeEdgeMap()` | `graph.makeEdgeMap(default: EdgePropertyValues())` |

If you saved a factory for later, wrap the call in a closure, for example
`let makeLabels = { graph.makeVertexMap() }`.

### Check cycles with union-find

Keep existing `isCyclic(using: .unionFind())` calls. If a generic helper used `UnionFindCyclicProperty<G>` to infer that `G` lists edges and calls `edges()` itself, add `G: EdgeListGraph` to that helper. The strategy needs only a vertex list and outgoing rows.

### Span a network with outgoing edges

Keep existing calls to `.kruskal()`, `.boruvka()` and the weighted tree and forest queries. If a generic helper used `Kruskal<G, Weight>` or `Boruvka<G, Weight>` to infer that `G` lists edges and calls `edges()` itself, add `G: EdgeListGraph`. A graph with an edge list keeps its original order and representatives.

### Use Bellman–Ford with outgoing edges

Keep existing calls to `.bellmanFord()` and `.bellmanFord(weight:)`. If a helper used `BellmanFord<G, Weight>` to infer that `G` lists edges and calls `edges()` itself, add `G: EdgeListGraph` explicitly.

A directed graph that lists edges keeps that order for events and equal-cost paths. Otherwise Bellman–Ford reads outgoing edges in vertex order. If you previously took a snapshot, keep it when you need to repeat searches over a single-pass source.

### Share selected values from an adjacency graph

On Swift 6.2 and later, `VertexPropertyValues`, `EdgePropertyValues`,
`AdjacencyList`, `AdjacencyMatrix` and `BipartiteAdjacencyList` no longer
conform to `Sendable`. A generic property can carry a mutable reference across
actors even when a graph copy has independent storage.

If both tasks need the graph, give the reader a snapshot when it only needs
topology. Replace `let input = graph` with `let input = graph.snapshot()` before
starting the task. This requires sendable descriptors and copies outgoing
incidences, including both directions of an undirected edge. When only the
receiver needs the graph, Swift 6 can transfer a fresh graph once if the sender
keeps no aliases to its mutable state.

`GraphProperty` now accepts actor-local values on every compiler. Add
`where P.Value: Sendable` to generic helpers that share a value from a property
key `P`. See <doc:PropertiesAndPropertyMaps#Sharing-property-values-across-actors>.

### Choose an assignment objective

Replace `.hungarian().minimizing(cost)` with `.hungarian(minimizing: cost)` and `.hungarian().maximizing(score)` with `.hungarian(maximizing: score)`. Both still maximize the number of pairs first. Chain `observing` on the resulting strategy. If you named the type directly, keep using `Hungarian.minimizing(cost)` or `Hungarian.maximizing(score)`.

### Choose a graph product

Pair the factors once with `let products = left.products(with: right)`. Choose a view according to how each step changes the two coordinates.

| Previous call | Replacement | Step |
| --- | --- | --- |
| `left.cartesianProduct(with: right)` | `products.cartesian()` | Follow one factor edge. |
| `left.tensorProduct(with: right)` | `products.tensor()` | Follow both factor edges together. |
| `left.strongProduct(with: right)` | `products.strong()` | Follow either edge or both together. |
| `left.lexicographicProduct(with: right)` | `products.lexicographic()` | Follow a right edge or move along a left edge to any right vertex. |

Only `lexicographic()` needs a right factor that can list vertices. It saves those vertices when you call it. If you also support earlier versions, the four initializers such as `CartesianProductGraph(left: left, right: right)` work across versions.

### Read neighbors through a view

Keep existing calls to `adjacentVertices(of:)`. If a helper reads neighbors only on a filtered, induced, edge-selected, ordered, reversed, undirected or mirrored view, its base graph no longer needs to conform to `AdjacencyGraph`. Keep the capabilities needed to build the view. For example, reversing a graph still requires `BidirectionalGraph`.

### Wrap a signed cost reader

Use `.nonnegative` around the same reader you would use for an unsigned cost. These replacements work on 0.13 as well.

| Previous call | Replacement |
| --- | --- |
| `.nonnegativeEdge(\.minutes)` | `.nonnegative(.edge(\.minutes))` |
| `.nonnegativeValue(\.fare.cents)` | `.nonnegative(.value(\.fare.cents))` |
| `.nonnegativeProperty(Fare.self)` | `.nonnegative(.property(Fare.self))` |
| `.nonnegativeProperty { $0[Fare.self] + 1 }` | `.nonnegative(.property { $0[Fare.self] + 1 })` |

If you saved `Price.nonnegativeValue` as a function, keep its function type and use `{ Price.nonnegative(.value($0)) }`. The check still runs when the algorithm reads an edge. A negative value traps on read, and a negative edge that goes unread can invalidate the result.

### Find parallel edges

Keep existing calls to `graph.edges(from: start, to: end)`. Generic helpers that collect every matching edge now need only `G: IncidenceGraph` and `G.VertexDescriptor: Equatable`. Keep `EdgeLookupGraph` when you also call `edge(from:to:)` to find a single edge.

### Group Eulerian queries

Move graph calls to ``EulerianQueries``. Keep the same arguments and strategies. Core includes the eligibility checks. Building a trail requires the Tours trait.

| In 0.13 | Now |
| --- | --- |
| `graph.hasEulerianPath()` | `graph.eulerian.hasPath()` |
| `graph.hasEulerianCycle(using: .dfs())` | `graph.eulerian.hasCycle(using: .dfs())` |
| `graph.eulerianPath()` | `graph.eulerian.path()` |
| `graph.eulerianCycle(using: .hierholzer())` | `graph.eulerian.cycle(using: .hierholzer())` |

For a saved method reference, replace `graph.hasEulerianPath` with `graph.eulerian.hasPath`. Strategy implementations and direct calls such as `strategy.eulerianPath(in: graph)` stay the same.

### Group Hamiltonian queries

With the Tours trait enabled, move these calls to ``HamiltonianQueries``. Keep your arguments, including any custom strategies, candidate ordering and observers.

| In 0.13 | Now |
| --- | --- |
| `graph.hamiltonianPath(from: start, using: search)` | `graph.hamiltonian.path(from: start, using: search)` |
| `graph.hamiltonianCycle()` | `graph.hamiltonian.cycle()` |
| `graph.hasHamiltonianPath()` | `graph.hamiltonian.hasPath()` |
| `graph.hasHamiltonianCycle(using: search)` | `graph.hamiltonian.hasCycle(using: search)` |
| `graph.satisfiesDirac()` | `graph.hamiltonian.satisfiesDirac()` |
| `graph.satisfiesOre()` | `graph.hamiltonian.satisfiesOre()` |

When you know both endpoints, `graph.hamiltonian.path(from: start, to: end)` uses backtracking. You can still supply your own search with `using:`. The strategy protocols and calls on strategies themselves are unchanged.

### Add edges by vertex label

Keep your existing `addEdges(providing:edges:)` calls and `MutablePropertyGraph` constraints. All four overloads now live on `MutableVertexPropertyGraph`. For a generic helper that takes pairs of labels, you can require `G: MutableVertexPropertyGraph & EdgeMutableGraph`. If each tuple includes a closure to configure the edge, use `G: MutableVertexPropertyGraph & MutableEdgePropertyGraph`.

### Choose the search operations a strategy supports

Keep calls such as `graph.search(fromAnyOf: starts, using: .bfs())`. A custom ``MultiSourceSearchAlgorithm`` now needs only `search(fromAnyOf:in:observation:)`. The graph uses that search to answer nearest-source distance and path queries too.

If your strategy also handles a single source, list ``SearchAlgorithm`` for visits and ``ShortestDistancesAlgorithm`` for distance maps in its conformance list. Apply the same rule to generic constraints. For example, a helper that compares a single start with several starts can use `A: MultiSourceSearchAlgorithm & ShortestDistancesAlgorithm` when it reads only distances.

For an observed strategy constrained only to `A: MultiSourceSearchAlgorithm`, use `A.Distance` and `A.SearchSequence` to name its associated types. On `ObservedAlgorithm<A>` these are `OriginDistance` and `OriginSearchSequence`. The single-source conformances keep their original names.

### Check distances from several sources

When you pass a map by reference, `shortestDistances(fromAnyOf:storingIn:using:)` now returns `Bool`, just like the single-source call. Existing statements can ignore the result. Saved function references returning `Void` keep working. Use a `Bool` return type when you need the completion flag.

If your custom strategy can stop early, pass an `isComplete` closure when constructing ``MultiSourceVisits``. The original initializer assumes that iteration finishes the search unless cancelled.

### Select spanning edges with Prim

Keep existing calls to `.prim()` and `.prim(weight:)`. If a generic helper used `Prim<G, Weight>` to infer edge equality and also compares descriptors itself, add `G.EdgeDescriptor: Equatable` to that helper. Prim needs only the weights for ordering and hashable vertices to track progress.

### Share dictionary overrides

Keep calling `base.overriding(changes)` with a dictionary. Rebuild clients that use the previous signature. The method now returns an ``OverriddenPropertyMap`` backed by a ``SparsePropertyMap``, just like `base.overriding(changes.propertyMap)`. Both views are `Sendable` when the base map and dictionary are `Sendable`.

### Read small integer costs

Keep your existing Dial and 0–1 BFS calls. Rebuild clients for the wider generic constraints on `.dial(maximumEdgeWeight:)` and `.zeroOneBFS()`. Both can now read any stored `BinaryInteger` within the strategy’s cost range. Distances still use `Int`.

For example, if each edge stores a `UInt8` cost of zero or one, replace `.zeroOneBFS(weight: .value { Int($0) })` with `.zeroOneBFS()`. Keep the explicit conversion if you also support 0.13.

### Share saved shortest-path labels

Keep existing `paths.distanceMap` and `paths.predecessorMap` calls and key paths. Both getters now return a read-only ``SavedPathMap`` in place of `some PropertyMap`. Generic helpers can keep accepting `PropertyMap`. Rebuild clients that use the previous getter signatures.

### Rank vertices using outgoing links

Keep calls to `graph.centrality(using: .eigenvector())`. A graph that lists vertices and outgoing edges can now compute the scores directly. If you only built an incoming edge index for this query, you can drop `indexingIncomingEdges()`.

A generic helper taking `EigenvectorCentrality<G>` previously inferred that `G` had incoming edges. If the helper also calls `incomingEdges(of:)` or `reversed()`, declare `G: BidirectionalGraph` explicitly.

### Choose a vertex order on outgoing edges

Keep existing calls to `vertexOrder(using:)`, `.greedy().ordered(using:)`, `.sequential(orderUsing:)` and `.louvain().ordered(using:)`. You can drop `indexingIncomingEdges()` when you only built the index to order vertices for one of these queries.

A helper constrained to `Order: VertexOrderingAlgorithm` can now receive an ordering for a graph with only outgoing edges. If the helper also needs incoming edges, add `where Order.Graph: BidirectionalGraph`. The same applies to helpers that inferred this capability from a concrete ordering or `SequentialColoring`.

### Detect communities from outgoing edges

Keep calls to `communities()` and `communities(using: .louvain())`. If you built a snapshot solely to list all edges for Louvain, you can now call the query directly. Keep the snapshot when several queries need to replay a single-pass source.

A helper that takes `Louvain<G>` and calls `edges()` or `edgeCount` on the graph must now declare `G: EdgeListGraph` explicitly.

### Insert a custom inline edge

Keep existing `graph.addEdge(edge)` calls. Generic helpers that only insert edges into an `InlineGraph` can drop `Edge: Equatable`. Keep that constraint for `contains(edge:)` and `remove(edge:)`.

### Choose the order of strong components

Keep existing calls to `.kosaraju()`. If a generic helper previously inferred `BidirectionalGraph` from `Kosaraju<G>` and also calls `incomingEdges(of:)` itself, declare `G: BidirectionalGraph` explicitly. Outgoing-only graphs still use Tarjan by default.

## Update from 0.12

Code that only calls graph operations and picks strategies by their factory, as in `using: .dijkstra(weight: .value)`, often needs no change.

### Keep the features that moved to a trait

This applies from Swift 6.2. Earlier versions include every feature.

Graph products, `complement()` and `expanded(initialState:transition:)` used to be part of the core and are now in the default DerivedGraphs trait. If your dependency lists its traits without `.defaults`, add `"DerivedGraphs"` to keep them. Filtered, reversed, undirected and memoized views stay in core.

Planarity used to be part of the core and is now a default trait. If your dependency lists its traits without `.defaults`, add `"Planarity"` to keep `isPlanar()`, `planarEmbedding()` and `planarDrawing()`. `PlanarEmbedding`, `PlanarDrawing` and the strategy protocols stay in core, so custom strategies work without the trait.

`satisfiesDirac()` and `satisfiesOre()` were core operations. They now need Tours, which is off by default, like the Hamiltonian searches that they support.

### Update call sites

| Previous API | Replacement |
| --- | --- |
| `PriorityItem` on Dijkstra, uniform-cost search, A* and Yen, `DepthFirstSearchVisits.DepthFirstFrame`, `ContractionHierarchy.Shortcut` | Use visits and events to observe searches, Yen candidates for alternatives and `ContractionHierarchySnapshot.EncodedShortcut` for serialized shortcuts. |
| Check only `isComplete` or empty all-pairs distances | Check `status` for `.complete`, `.incomplete` or `.negativeCycle`. A reachable negative cycle invalidates a single-source row. Any negative cycle invalidates a full table. |
| `KeyedGraph<Key, Void, Weight>`, `graph[key] = ()` | Use `WeightedGraph<Key, Weight>` and `graph.addVertex(key)`. Replace absent edge values with `NoValue` too. Both values must support coding to save a keyed graph. |
| `.dijkstra()` with signed values | Use `.dijkstra(weight: .nonnegative(.value))` for known nonnegative values. For negative costs on an incidence graph with a vertex list, use `.bellmanFord()` from one source at a time. See <doc:PropertiesAndPropertyMaps#Choose-a-search-for-signed-costs>. |
| Concrete view methods for `costFromBase(_:)` | Existing calls keep working. In generic code, constrain `View: EdgeProjectingGraph` and pass a `CostDefinition<View.BaseGraph, Cost>` to `view.costFromBase(cost)`. |
| Assigning a value or `nil` to `graph[from: a, to: b]` in development versions | Use `graph.updateFirstEdge(from: a, to: b, value: value)` or `graph.removeEdges(from: a, to: b)`. The defaulted subscript remains writable. |
| A strategy with both destination and predicate searches | Keep calling `shortestPath(from:to:in:)` and `allShortestPaths(from:to:in:)`. Omitting `observation:` now calls the same destination implementation as passing `nil`. |
| A distance strategy returning a new map | Implement the `inout` form of `shortestDistances(from:in:storingIn:observation:)`. Return `true` for a complete, valid row and `false` otherwise. |
| `let cost: Cost<Int> = nil` | Use `.infinite`. For a `Cost<Int>?`, `nil` still means the entry is missing. |
| An `EdgeStorage` that implements only `addEdge(from:to:)` | Implement `addEdgeWithChanges(from:to:)` instead. Return `EdgeInsertion(edge: edge)`, including `removedEdges:` with the old endpoints if any edge was displaced. |
| `Kosaraju(on: graph).stronglyConnectedComponents()` and the other `Engine(on: graph)` types | Query the graph and select the strategy: `graph.stronglyConnectedComponents(using: .kosaraju())`. |
| `addEdge(from:to:value:)` on a `WeightedGraph` returned `nil` when an endpoint was missing | The edge is added together with its missing endpoints, and the result is no longer optional. Check `contains(vertex:)` first if a new vertex would be a mistake. |
| `averageDegree:` in `.barabasiAlbert` and `randomScaleFreeGraph` | Renamed to `edgesPerVertex:` and now an `Int`. The same number gives the same graph. The average degree was always about twice this number. |
| `chromaticNumber` on a coloring | Use `colorCount`. It is the number of colors in this coloring, which can exceed the graph’s chromatic number. |
| `result.isClique(vertices)` | Use `result.contains(clique: vertices)` to check for a complete group in the saved result. |
| `maximalCliqueSize` | Renamed to `maximumCliqueSize`. It is the size of a largest clique. |
| `depth()` on a visit as a `UInt`, and `UInt` limits in `withinHops(_:)`, `withinDepth(_:)`, `iterativelyDeepeningDFS(maxDepth:)` and `indexed(throughDepth:)` | Hops and depths are `Int`. Remove conversions such as `UInt(limit)`, and return an `Int` from `depth()` in a ``BreadthFirstVisit`` of your own. A negative limit stops the program. |
| `visit.depth(of:)` on a BFS visit returned `.reachable(depth:)` or `.unreachable` | It returns an `Int`, or `nil` for a vertex that the search has not reached, like the same method on a DFS visit. In place of comparing two of them with `<`, supply a value for `nil`, as in `depth ?? .max`. |
| `colorGraph()`, `findCliques()`, `detectCommunities()` and `orderVertices()` | Named after their results: `coloring()`, `cliques()`, `communities()` and `vertexOrder()`. The arguments and results are the same. |
| `for (source, distances) in graph.distanceRows(using: strategy)` | Use `for row in graph.distanceRows(using: strategy)` and read `row.source`, `row.distances` and `row.isComplete`. |
| `color(graph:)`, `findCliques(in:)`, `detectCommunities(in:)` and `orderVertices(in:)` in a strategy of your own | Rename them to `coloring(in:)`, `cliques(in:)`, `communities(in:)` and `vertexOrder(in:)`. |
| Repeated vertices in `VertexPartition(groups:)` | Keep the input arrays separately if memberships overlap. The partition now keeps only each vertex’s last occurrence, preserving empty group positions. |
| `Path` | Renamed to ``GraphPath``. Its members are the same. |
| `cacheInOutEdges()` | Renamed to `indexed()`. It returns the same store. |
| Topological `shortestDistances(from:weight:)` and `longestDistances(from:weight:)` | Call `checkedShortestDistances(from:weight:)` or `checkedLongestDistances(from:weight:)`. Update unsigned DAG calls too. The old unsigned spelling warns because Dijkstra can return a partial dictionary. To request that behavior explicitly, use `shortestDistances(from: source, using: .dijkstra(weight: weight))`. |
| `Prim(edgeWeight: cost)`, and the same label on `Kruskal`, `Boruvka` and `StoerWagner` | Use `weight:`, as the factories do. |
| `minCutEdges` and `isMinCutEdge(_:)` on a maximum flow | Use `cutEdges` and `isCutEdge(_:)`, as on a minimum cut. |
| `CycleGraph(n:)`, `PathGraph(n:)` and `CompleteGraph(count:)` | Use `vertexCount:`. |
| `StarGraph(n:)`, `WheelGraph(n:)` and `LadderGraph(n:)` | Use `leafCount:`, `spokeCount:` and `rungCount:`. The number stays the same. |
| `CompleteBipartiteGraph(m:n:)` and `CompleteGraph(m:n:)` | Use `leftCount:` and `rightCount:`. |
| `center` of a `StarGraph` | Renamed to `hub`, as on a `WheelGraph`. |
| `isLeaf(vertex:)` at the root of a rooted tree | It checks for no children, like `isLeaf(_:)`. Use `degree(of:) == 1` if you need the number of edges. Other vertices and other graphs give the same answer as before. |
| `contains(_:)` on an ``IndexedRootedTree`` or ``IndexedTree`` | Renamed to `contains(vertex:)`, which every graph that lists its vertices has. |
| `makeVertexCollection(_:)` and `makeEdgeCollection(_:)` | Call the closure yourself. |
| `minimumCut(on:observation:)` on a `StoerWagner` | Use `minimumCut(in:observation:)`, as on every other strategy, or `graph.minimumCut(using:)`. |
| Generic code that multiplies the `Weight` of a ``MinimumCutAlgorithm`` or ``MinimumCutResult`` | Add `Weight: Numeric` to your function. A minimum cut only adds and compares weights. |
| `hasHamiltonianCycle(using: .standard(), oreAlgorithm: .standard(), cycleAlgorithm: search)` and the same call for a path | Use `hasHamiltonianCycle(using: search)`. Add `diracAlgorithm:` and `oreAlgorithm:` to replace a test. |
| `visit.predecessorEdge()` and `visit.predecessor(in:)` stopped the program on the first visit | They return an optional, which is `nil` for the vertex where the search started. |
| `visit.path(in:)` and `visit.path(to:in:)` returned an array of `(vertex:edge:)` pairs | They return an optional ``GraphPath``. Its `vertices` start with the source, which the array left out, and its `edges` are the same. |
| `visit.shortestPath(to:in:)` | Use `visit.recordedPath(to:in:)` for the recorded route, `visit.path(in:)` for the current vertex or `search.settledPaths().path(to:)` for a settled route. |
| `NamedColor(integerValue:)` and the same initializer on your own `RawRepresentable` palette | The result is `nil` for a number without a color. A palette that implements the initializer itself needs no change. |

### Read neighbors in the direction of the edges

`adjacentVertices(of:)` lists the destinations of outgoing edges on every graph.
Adjacency lists, adjacency matrices and keyed graphs used to include the sources
of incoming edges and list each neighbor once. They now list a neighbor once per
parallel edge and return an `Array`, as other representations already did.

Use `weakNeighbors(of:)` where you relied on both directions or on distinct
neighbors. It returns the same vertices in the same order as before. Use
`predecessors(of:)` for the sources of incoming edges alone.

### Read vertices and edges without Swift Collections

Graphs and edge stores no longer return `OrderedSet` or `OrderedDictionary`.
A result that is kept in a set is now a ``UniqueElements``. It keeps its order,
and `contains(_:)`, `firstIndex(of:)` and integer subscripts work as before.
Queries that build a new result, such as `outgoingEdges(of:)` on an adjacency
matrix, return an `Array`, and compressed sparse rows return their own collection.

Wrap a result in `OrderedSet` or `Set` for set algebra. Do the same where your
code names the old type. `GridGraph` takes its directions as a ``UniqueElements``,
so `.orthogonal` and array literals keep working. Only a grid creates its edge
sequences now, so call `grid.edges()` instead of `GridGraph.Edges(width:height:directions:)`.

### Accept a sequence of outgoing edges

`LazyIncidenceGraph` accepts a `Sequence` of neighbors or edges. Existing
array and collection providers keep their types. If a generic function used
the graph type to infer that `Edges` was a collection, write that constraint
explicitly when you need indexing or a custom traversal for materialization.

```swift
func copy<Edges: Collection>(_ graph: LazyIncidenceGraph<Int, SimpleEdge<Int>, Edges>) -> AdjacencyList {
    graph.materialize(from: 0, using: .bfs())
}
```

For a single-pass sequence, use `graph.outDegree(of: vertex)` to count the
outgoing edges and `graph.materialize(from: start)` to copy a finite graph.

### Get sequences from the graph

You can no longer create the sequences that a graph returns, such as
`CycleGraph.Edges`, their iterators, or the values that algorithms report in their
events. Ask the graph instead: `graph.edges()` returns the sequence and
`graph.edges().makeIterator()` a new iterator. The type names remain available.
Only a search creates its visits and queue entries.

### Expect new events

Event enums can gain cases in any release. End a `switch` over an event with
`default`, or with `@unknown default` to get a warning when a case is added.
With Swift 6.3 a switch that only lists today's cases is an error in the Swift 6
language mode and a warning in the Swift 5 mode. Observers of a single event,
such as `.observing(.edgeRelaxed)`, need no change.

`VF2` no longer declares `edgeExamined`. It never sent the event,
because the search compares whole neighborhoods. Observe `mappingTried` for each
pair of vertices it compares. Weisfeiler–Lehman refinement still sends
`edgeExamined`.

`GreedyColoring`, `DSatur` and `SequentialColoring` no longer
declare `vertexSkipped`. They color every vertex and never sent it.
`WelshPowell` still sends it for vertices that an earlier color class took.

### Read the total of a spanning forest

A spanning forest now exists even when its total does not fit the weight type. The `totalWeight` of a tree or forest is optional. Unwrap it before doing arithmetic. Choose a wider weight type if you need a total that does not fit.

### Update explicit type references

Only code that spells out a type needs these changes. Calls that use a factory, such as `using: .dijkstra(weight: .value)`, stay the same.

A strategy now has the name of its factory, so `.bfs()` makes a `BreadthFirstSearch`. The task is part of the name only where the rest does not identify the algorithm, as in `GreedyColoring`. Type names spell out breadth-first and depth-first. A name that ends in `Algorithm` is always a protocol.

| Retired strategy | Current name |
| --- | --- |
| `BFSSearch`, `BFSTraversal`, `BreadthFirstPaths` | `BreadthFirstSearch` |
| `ContextualBFSSearch` | `ContextualBreadthFirstSearch` |
| `DFSSearch` | `DepthFirstSearch` |
| `DFSOrderedSearch`, `DFSTraversal` | `OrderedDepthFirstSearch` |
| `IterativelyDeepeningDFSSearch`, `IterativelyDeepeningDFSTraversal` | `IterativelyDeepeningDepthFirstSearch` |
| `DijkstraSearch`, `DijkstraShortestPathAlgorithm` | `Dijkstra` |
| `AStarSearch`, `AStarShortestPathAlgorithm` | `AStar` |
| `UniformCostSearchAlgorithm` | `UniformCostSearch` |
| `DialShortestDistances` | `Dial` |
| `YenShortestPath`, `YenKShortestPath` | `Yen` |
| `JohnsonShortestPath`, `FloydWarshallShortestPath` | `Johnson`, `FloydWarshall` |
| `ContractionHierarchyAlgorithm` | `ContractionHierarchyShortestPath` |
| `DFSAllPathsAlgorithm` | `DepthFirstAllPaths` |
| `BidirectionalBFS` | `BidirectionalBreadthFirstSearch` |
| `DFSTopologicalSort`, `DFSConnectedComponentsAlgorithm` | `DepthFirstTopologicalSort`, `DepthFirstConnectedComponents` |
| `BFSBipartitePropertyAlgorithm`, `DFSBipartitePropertyAlgorithm` | `BreadthFirstBipartiteProperty`, `DepthFirstBipartiteProperty` |
| `DFSCyclicPropertyAlgorithm` | `DepthFirstCyclicProperty` |
| `LifelongPlanningAStar`, `AnytimeRepairingAStar` | `LPAStar`, `ARAStar` |
| `LifelongPlanningPlanner` | `LPAStarPlanner` |
| `TarjanStronglyConnectedComponentsAlgorithm` | `TarjanStronglyConnectedComponents` |
| `DSaturColoringAlgorithm`, `WelshPowellColoringAlgorithm` | `DSatur`, `WelshPowell` |
| `SequentialVertexColoringAlgorithm` | `SequentialColoring` |
| `ReverseCuthillMcKeeOrderingAlgorithm` | `ReverseCuthillMcKee` |
| `BronKerboschCliqueDetectionAlgorithm` | `BronKerbosch` |
| `LouvainCommunityDetectionAlgorithm` | `Louvain` |
| `PageRankCentralityAlgorithm`, `PredecessorBetweenness` | `PageRank`, `PredecessorBetweennessCentrality` |
| `VF2Isomorphism` | `VF2` |
| `WeisfeilerLehmanIsomorphism`, `EnhancedWeisfeilerLehmanIsomorphism` | `WeisfeilerLehman`, `EnhancedWeisfeilerLehman` |
| `ChrobakPayneDrawing` | `ChrobakPayne` |
| `BacktrackingHamiltonian`, `HeuristicHamiltonian` | `BacktrackingHamiltonianPath`, `HeuristicHamiltonianPath` |
| `DFSTreePropertyAlgorithm` | `SinglePassTreeProperty` |
| `RandomGraphAlgorithmWithGenerator` | `WithGenerator` |
| `MaxFlowAlgorithm`, `MaxFlowResult` | `MaximumFlowAlgorithm`, `MaximumFlowResult` |
| `MinCostFlowAlgorithm`, `MinCostFlowResult` | `MinimumCostFlowAlgorithm`, `MinimumCostFlowResult` |

The remaining strategies only lose the `Algorithm` suffix, for example `GreedyColoring`, `SmallestLastVertexOrdering` and `UnionFindCyclicProperty`. `DFSOrder` and `DFSRevisitPolicy` are now `DepthFirstOrder` and `DepthFirstRevisitPolicy`. The storage that `indexed()` returns is an `IndexedEdgeStorage` in place of a `CacheInOutEdges`. Use `.bfs()` and `.dfs()` for the factories.

A search strategy returns a sequence of visits. That sequence has the strategy’s name with `Visits` added, and its elements are called `Visit` instead of `Result`. It takes `weight:` in place of `edgeWeight:`, like the strategy.

| Retired sequence | Current name |
| --- | --- |
| `BreadthFirstSearch`, `DepthFirstSearch` | `BreadthFirstSearchVisits`, `DepthFirstSearchVisits` |
| `Dijkstra(on:from:edgeWeight:)`, `AStar(on:from:edgeWeight:heuristic:calculateTotalCost:)` | `DijkstraVisits`, `AStarVisits` |
| `UniformCostSearch(on:from:edgeWeight:)`, `DialSearch` | `UniformCostSearchVisits`, `DialVisits` |
| `IterativelyDeepeningDFSSearchIterator`, `IterativelyDeepeningDFSIterator` | `IterativelyDeepeningDepthFirstSearchVisits` and its `Iterator` |
| `DFSAllPaths(graph:source:destination:maxLength:)` | `SimplePaths` |

Events belong to the strategy. `Dijkstra<Roads, UInt>.EventCases.edgeRelaxed` and `BreadthFirstSearch<Roads>.EventCases.vertexExamined` keep their spelling, and so does `BreadthFirstSearch<Roads>.TraversalCandidate`.

## Update from 0.11 or earlier

Use the graph operation to choose the answer. Supply a cost when it matters, then choose a strategy if you need to change how the search runs.

```swift
let roads = WeightedGraph<String, UInt> {
    ("A", "B", 2)
    ("B", "C", 3)
    ("A", "C", 8)
}

let direct = roads.shortestPath(from: "A", to: "C")
let cheapest = roads.shortestPath(from: "A", to: "C", weight: .value)
let price = roads.shortestDistance(from: "A", to: "C", weight: .value)
let ties = roads.allShortestPaths(from: "A", to: "C")
```

The direct road has the fewest hops. The cheapest route goes through B and costs five. The last call returns all minimum-hop paths. Their number can grow exponentially. Use `shortestPathCount` to count them or `shortestPathSequence` to consume them incrementally.

### Give a strategy its operation as context

Calls such as `graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .value))`
keep their spelling. A helper that requires both `ShortestPathAlgorithm<Network>`
and `ShortestDistanceAlgorithm` can also accept `.dijkstra(weight: .value)`.
For a helper constrained only to ``AlgorithmObserving``, pass the concrete strategy
`Dijkstra<Network, UInt>(weight: .value)`.
Rebuild binary clients after updating.

### Refresh saved contraction hierarchies

Pass your decoded snapshot to `ContractionHierarchy.restore(from:graph:weight:)`
with a fresh traversal of the original graph and the same costs. Unversioned
and version 2 snapshots can be missing shortcuts, even when decoding succeeds.
Restoration repeats preprocessing in the saved contraction order for these
snapshots. Store the result of `snapshot()` on the restored hierarchy to use
the version 3 format. Later restores reuse the saved shortcuts.

### Replacing a binary child

If your type relies on the default setters of ``MutableBinaryIncidenceGraph``,
an occupied position now returns `nil` even for a live child. Previously a
rejected insertion could discard the old edge and its properties.

To support replacement, implement `setLeftNeighbor(of:to:)` and
`setRightNeighbor(of:to:)` on your conformer. Validate both vertices and
any insertion constraints before displacing the old edge. A wrapper can
forward both calls directly to its backing graph. The built-in binary
adjacency list already supports replacement in either position.

### Choose the tree guarantee your code uses

| Previous spelling | Use now |
| --- | --- |
| `T: Tree` when you read `tree.root`, or a custom tree conformance that supplies a root | `T: RootedTree` or conform to ``RootedTree`` |
| `T: Tree` when you only need one connected acyclic component | Keep `T: Tree` |
| `T: Tree` for operations on children across one or more hierarchies | `T: RootedForest` |
| `RootedTree<Base>` in a stored property or return type | `IndexedRootedTree<Base>` |
| `paths.predecessorTree()` on a bound result | `paths.tree()` for an indexed rooted tree with equatable edge descriptors |
| `paths.tree()` for a mutable keyed graph | `paths.makePredecessorGraph()` |
| An array from `forest()`, `rootedForest()` or `dominatorForest(from:)` | Use the result's `trees` to iterate components or `tree(containing:)` to look one up |

The result of `retainingEdges(_:)` is now ``SelectedEdges``. An explicit
`InducedSubgraph<FilteredGraphView<Base>>` annotation for `induced(byEdges:)`
becomes `InducedSubgraph<SelectedEdges<Base>>`. See <doc:GraphConcepts> for
the guarantees preserved by graph views.

### Choose the spanning result

Code that needs a total weight even on disconnected graphs can call
`minimumSpanningForest(weight:)` or `minimumSpanningForest(using:)`.
Use `minimumSpanningTree` when the caller needs exactly one tree.
It returns nil for empty or disconnected coverage.

```swift
let forest = roads.minimumSpanningForest(weight: .value)
if let weight = forest.totalWeight { print(forest.treeCount, weight) }
if let tree = roads.minimumSpanningTree(weight: .value) {
    let hierarchy = tree.rooted(at: depot)
}
```

Use `edges()` and `vertices()` to enumerate a result. The concrete
types are `MinimumSpanningTree<Base, Weight>` and
`MinimumSpanningForest<Base, Weight>`. Both retain the base graph.

For a single component, use `roads.minimumSpanningTree(using: .prim(weight: .value).startingAt(depot))`.
For a reusable strategy, replace `Prim(edgeWeight: cost, startVertex: depot)`
with `Prim(weight: cost).startingAt(depot)`. Omit the start to use
`minimumSpanningForest(using:)`.

Custom strategies that select one tree conform to ``MinimumSpanningTreeAlgorithm``
and implement `minimumSpanningTree(in:observation:)`. Use
`MinimumSpanningTree(in:vertices:edges:totalWeight:)` to validate the selection.
Strategies that span all components conform to ``MinimumSpanningForestAlgorithm``
and implement `minimumSpanningForest(in:observation:)`. The protocol provides
the single-tree query. For direct calls, use `minimumSpanningTree(in:)` or
`minimumSpanningForest(in:)` in place of `minimumSpanningTree(on:)`.

### Replace the Advanced trait

On Swift 6.2 and later, replace `"Advanced"` in your package dependency with the families you use. For example, a client that only finds maximal cliques needs `traits: [.defaults, "Cliques"]`. To keep all three families, change the dependency as follows.

```diff
- traits: [.defaults, "Advanced"]
+ traits: [.defaults, "Tours", "Cliques", "Isomorphism"]
```

If you disabled the defaults, continue to omit `.defaults`. Clients using just the defaults, `Full` or an earlier Swift manifest need no change. Checking `graph.eulerian.hasPath()` or `graph.eulerian.hasCycle()` still works in Core.

### Choose package traits

On Swift 6.2 and later, keep the default Pathfinding, Connectivity, Planarity and DerivedGraphs features and add planning with `traits: [.defaults, "Routing"]` on your package dependency. Routing enables Pathfinding. Full includes every feature. Earlier manifests include all features.

| Enable | When you use |
| --- | --- |
| Routing | Timetables, Pareto costs, improving solutions, coordinated schedules, incremental planners or landmarks |
| Analysis | Centrality, coloring, community detection or vertex ordering |
| Optimization | Matching, flow, cuts, spanning trees or streamed spanning edges |
| Tours | Eulerian and Hamiltonian paths and cycles, Dirac and Ore conditions |
| Cliques | Maximal clique enumeration and collection with Bron–Kerbosch |
| Isomorphism | Graph comparison and vertex mappings with VF2 and Weisfeiler–Lehman |

Analysis, Optimization, Tours, Cliques and Isomorphism also govern graph operations that take a custom strategy. For example, `graph.centrality(using: mine)` requires Analysis. A custom strategy can still conform to `CentralityAlgorithm` and run as `mine.centrality(in: graph)` without that trait.

`shortestRoute(from:to:visiting:)` and the `.heldKarp` and `.twoOpt` strategies need Pathfinding even when they count hops. A custom `StopRouteAlgorithm` still works without that trait.

Use `pathSolutions(from:to:using:)` in place of `solutions` and `agentSchedules(for:using:)` in place of `routes`. For vector costs, replace conformance to `ParetoPathsAlgorithm` with `ParetoRouteAlgorithm` and set `Costs` to `[Distance]`. Both multi-objective factories remain available.

### Check what a search established

- A saved single-source row has an `isComplete` flag. If a budget or cancellation interrupted the search, finite settled labels remain useful. An infinite label then means the search recorded no settled distance. Only a complete, valid row establishes disconnection under the chosen rules.
- With `shortestDistances(from:storingIn:using:)`, pass a map by reference to receive a completion Boolean. Implement this overload in custom strategies that can stop early. The map-returning overload alone implies completion unless the graph was cancelled. Global distance metrics decline incomplete rows.
- A BFS visit's settled distance is now `Int` for one or many sources, like its depth and the hop limits.
- For a weighted visit, replace `distance(of:)` with `distance(to:)`. Use `visit.recordedPath(to: destination, in: graph)?.vertices` or `?.edges` for a specific destination. An unreachable destination yields `nil`. The current visit still has `vertices(in:)`, `edges(in:)` and `path(in:)`. A label for another vertex may be tentative.
- Use `.allowing { from, to in … }` or `.withinHops(n)` to retain ties. The one-argument `.allowingTraversal { step in … }` returns `ContextualBreadthFirstSearch`, which can find a single path. Counting or merging arrivals with different histories could lose a valid continuation. Include relevant history in the vertex using `expanded(initialState:transition:)` when counting those routes.

See <doc:ReusingResults> for saved rows, resumable searches and memoized lookups.

### Replace calls that were renamed or removed

| Previous API | Replacement |
| --- | --- |
| Strategy factories with `edgeWeight:` or `capacityCost:` | Use `weight:` or `capacity:`. |
| `.bfs().singleSource()` | Pass `.bfs()` directly. |
| `TraversalPolicy` and `.applying(rule)` | Pass a two-argument predicate to `.allowing(rule)`. Chain `.excluding` or `.disallowing` as needed. |
| `.depthLimitedDFS(maxDepth: n)` | Use `.dfs().withinDepth(n, revisiting: .whenShallower)` to reopen vertices reached later at a smaller depth. |
| Configured `unweightedDistance` and `unweightedDistances` | Use `shortestDistance` and `shortestDistances` with `using: .bfs()`. For plain hop counts, see the update from 0.14. Custom `BreadthFirstVisit` sequences can use `recordDepths(in: &map)` or read `depth()` on the first matching visit. |
| Graph-level `maximumEdgeWeight:` | Use `shortestDistances(from: start, using: .dial(maximumEdgeWeight: 3, weight: .value))`. The weight provider is stored. Copy any borrowed data needed by an escaping `.edge` closure. |
| Point-query `.johnson` or `.floydWarshall` | Save `graph.shortestPathsForAllPairs(using: .johnson(weight: cost))` or the Floyd–Warshall table and call `table.path(from: a, to: b, in: graph)`. |
| Point-query `.contractionHierarchy` | Prepare `graph.contractionHierarchy(weight: cost)` once per fixed graph and cost definition. Call `index.shortestPath(from: a, to: b)`. |
| Point-query `.yen` | Use `kShortestPaths(from:to:k:using:)` for ranked alternatives. |
| `topologicalGenerationsResult()` | Use `graph.topologicalSort(using: .kahn()).generationsResult(in: graph)` for a cycle witness or `graph.topologicalGenerations()` for optional batches. `readyGenerations()` can yield work before a cycle blocks progress. |
| `weakComponents()` and `strongComponents()` | Use `weakComponentSequence()` and `strongComponentSequence()`. Each new iterator starts fresh work. |
| `isomorphismResult(with:)` | Use `findIsomorphism(to:)` for the optional mapping or `isIsomorphic(to:)` for a Boolean. |
| `orderVerticesForBandwidthReduction()` | Use `vertexOrder(using: .reverseCuthillMcKee())`. |
| `transpose()`, `isBipartiteSimple()`, `PetersonGraph` | Use `reversed()`, `isBipartite()`, `PetersenGraph`. |
| `.boyerMyrvold()` or `.hopcroftTarjan()` | These selectors ran Left–Right. Use `.leftRight()` and update observers to its events. `planarEmbedding()` and `planarDrawing()` need the Planarity trait, which is enabled by default. |
| Independent fields in `MatchingResult` | Use the failable `MatchingResult(matchingEdges: edges, in: graph)` to validate pairs and derive both partitions. |
| `DFSOrder` with a `SharedBuffer` | Call the supplied closure as `emit(vertex)`. Keep any state for your custom order inside its observation factory. |
| Array stack methods and public queue helpers | Use `append` and `popLast` for a stack. Keep queue or heap storage in the client that owns it. |

Uniform-cost search is available through `.dijkstra(weight: cost).skippingSettledDestinations()`. It skips policy checks, weight reads and relaxation events for edges into settled vertices. See <doc:ObservingAlgorithms>.
