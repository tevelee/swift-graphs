# Changelog

Changes that affect people who use Swift Graphs, newest first. [Add an entry](CONTRIBUTING.md#changelog) when your change is one of them.

## Unreleased

### Changed

- Mapping and filtering built-in search visits and DFS simple paths now defer work. Use `Array` to retain the results across iterations.
- Use `AlgorithmResults` for observable streams, including queries on `graph.lazy`. Mapping and filtering now defer work on all of these streams. Collect with `Array` to preserve eager evaluation and reuse across iterations.
- Replace `graph.readyGenerations()` with `graph.lazy.topologicalGenerations()` to process ready batches as they become available. A cycle can leave a partial schedule. Use `graph.topologicalGenerations()` to validate the entire schedule first.
- Stream ties, components and maximal cliques with `graph.lazy.allShortestPaths`, `graph.lazy.connectedComponents()`, `graph.lazy.stronglyConnectedComponents()` and `graph.lazy.cliques()`. Write weak component labels with `connectedComponents(storingIn:)`. For individual source rows, use `graph.lazy.shortestDistancesForAllPairs(repeating:)` or `graph.lazy.shortestPathsForAllPairs(repeating:)`.
- Call tour checks, paths, cycles and graph products directly on the graph. For example, replace `graph.eulerian.hasCycle()` with `graph.hasEulerianCycle()`, `graph.hamiltonian.path()` with `graph.hamiltonianPath()` and `left.products(with: right).cartesian()` with `left.cartesianProduct(with: right)`. See [the migration guide](Sources/Graphs/Graphs.docc/Migration.md#call-tour-and-product-operations-directly).
- Count hops with `shortestDistance(fromAnyOf:to:)`, `shortestDistance(fromAnyOf:until:)` and `shortestDistances(fromAnyOf:)`. These replace `unweightedDistance` and `unweightedDistances`. Pass distance maps with `storingIn: &map`. Saved multi-source writers with an explicit strategy now return `Bool`.
- The compiler now names the missing trait when you observe a tour strategy or customize and observe a graph comparison.
- Swift 6.2 and later now offer separate `Tours`, `Cliques` and `Isomorphism` traits. [Replace `Advanced`](Sources/Graphs/Graphs.docc/Migration.md#replace-the-advanced-trait) with the families you use. The defaults and `Full` are unchanged.
- Filtered views count incoming and outgoing edges directly on ordinary directed and undirected rows. Once a view retains rows, degree queries reuse them.
- When a custom strategy can save either one or all optimal predecessors, `shortestPaths(from:using:)` now infers `ShortestPathsWithAllPredecessors`. Specify `SingleSourceShortestPaths` to keep one predecessor.
- Select one component with `.prim().startingAt(depot)` or `.prim(weight: cost).startingAt(depot)`. These replace the two `startVertex:` factories.
- Core now points to the Pathfinding trait when a weighted search filters steps or observes edge relaxations, including searches from multiple sources.
- A* now infers stored weights for strategies shared across search, path and distance queries.
- Core now suggests enabling Pathfinding when a Dijkstra, uniform-cost or A* query uses a filter, limit or observer before `.until`.
- Code completion now suggests `.until { … }` after `.dijkstra()`, `.dial(maximumEdgeWeight:)` and `.zeroOneBFS()` in path and distance queries.
- Reassign `route = route.until { … }` after attaching observers. The strategy keeps its observers and releases its previous goal when no other copy uses it.
- When a numeric capacity or cost cannot accept `.nonnegative(…)`, the compiler now suggests passing the inner reader directly. For example, use `.value` for an `Int` capacity stored on the edge.
- When you pass an inline edge field to `.value(…)`, the compiler now suggests `.edge(…)` to read it from the descriptor.
- When a named edge cost cannot be read, the compiler now points to `EdgePropertyGraph` and explains when to use `.value` or `.edge` instead.
- On indexed trees and forests, `path(from:to:)` now follows saved edges in time proportional to the path length. Neither it nor `path(to:)` on a rooted index needs to read endpoints from the original graph.
- Compute a planar embedding or drawing from a vertex list and outgoing rows. Existing calls keep their spelling. A helper that reads the edge list through an embedding or drawing strategy `A` now needs `where A.Graph: EdgeListGraph`.
- Compare graphs with `isIsomorphic(to:)` and `findIsomorphism(to:)` using just a vertex list and outgoing rows. If a generic helper reads an edge list through an isomorphism strategy `A`, add `where A.Graph: EdgeListGraph`.
- When a graph lacks numeric edge values, the compiler now suggests how to supply capacities to `.dinic()`, `.edmondsKarp()` and `.fordFulkerson()`.
- Compute maximum and minimum-cost flows from a vertex list and outgoing rows. Filters that split an undirected pair keep both directed loop incidences. If you observe a maximum-flow or minimum-cost flow strategy without enabling `Optimization`, the compiler now names the missing trait. Generic strategy helpers that call `edges()` need `where A.Graph: EdgeListGraph`.
- Find the global minimum cut with `minimumCut(weight:)` or `.stoerWagner()` on a graph that lists vertices and supplies outgoing edges. A separate edge list is optional. Clients can specialize edge collection for directed graphs. A one-way filter preserves crossings from either endpoint even with a single-pass vertex list.
- Choose a matching strategy from the algorithms your graph supports. When a bipartite graph supplies partitions and outgoing edges without a vertex list, code completion offers Hopcroft–Karp and both Hungarian objectives. Blossom still requires a vertex list. If you attach an observer without enabling `Optimization`, the compiler now names the missing trait.
- Solve bipartite matchings with just the two partitions and outgoing edges. Hopcroft–Karp and Hungarian now read each partition once, even when `vertices()` joins the same single-pass sequences. When several assignments tie, the selected edges can change.
- Distance strategies can fill a fresh map without copying its storage. When calling a strategy directly with an explicitly `borrowing` parameter, pass `storingIn: copy seed`.
- After chaining vertex and edge filters, `successors(of:)` and `predecessors(of:)` reuse the endpoint found while checking each edge, including when you call `withTaskCancellation` between filters or after them.
- Pass a vertex directly to `isSource(_:)`, `isSink(_:)`, `isIsolated(_:)` and `isLeaf(_:)`.
- Replace `filtered(includeVertex:includeEdge:)` with `filter(vertices:edges:)`. It requires both arguments so that a lone trailing closure cannot change meaning between Swift language modes. Use `filterVertices` or `filterEdges` for one rule. Replace `filtered()` with the original graph or `filterVertices { _ in true }` when you need the view.
- `adjacentVertices(of:)` now offers only the graph’s own neighbor sequence. On graphs with lazy rows, use `Array(graph.adjacentVertices(of: start))` to collect the whole row or `first(where:)` to stop at a match.
- Choose breadth-first and depth-first strategies with `.bfs()` and `.dfs()`. The concrete types keep their full names.
- Use `shortestDistance` and `shortestDistances` for hop counts as well as costs. Like `shortestPath`, they count edges unless you pass `weight:` or choose a strategy with `using:`.
- Name the key when computing a property with `withVertexProperty(for:_:)` or `withEdgeProperty(for:_:)`, even when the result type supplies it.
- When a `.dag()` query observes edges, the compiler now names the missing Connectivity trait even with a typed event handler.
- Read a custom shortest-path visit with `recordedPath(to:in:)` when the vertices conform to `Equatable`. Checking for cycles no longer needs a set of visited vertices.
- Build a predecessor tree or mutable graph from a saved shortest-path row even when the bound graph cannot list vertices. Supply `vertexOrder:` when saving the row.
- Add a fallback to switches over `VerificationError`. Compilers that support `@nonexhaustive` require one so new checks can report additional failures.
- Pass the pair from `bipartition()` directly to `graph.verify(bipartition:)`. Replace `verifyBipartition(left:right:)` and `verifyOddCycle(_:)` with `verify(bipartition:)` and `verify(oddCycle:)`.
- Inspect saturated edges and residual graphs after a maximum-flow strategy consumes single-pass vertex and edge lists. Built-in results keep the original order, including repeated edges and isolated vertices.
- When checking a saved maximum flow, an unlisted source or an edge in the wrong outgoing row now skips the destination lookup, including on listed undirected edges.
- `BipartiteGraph.allVertices()` requests each partition as iteration reaches it. Reading a left-side prefix leaves a single-pass right partition untouched.
- When a vertex appears on both sides, `matching.verify(in:)` now stops at the overlap and throws `VerificationError.invalidPartition` instead of `invalidMatching`.
- `MatchingResult(matchingEdges:in:)` stops reading the right partition as soon as a vertex also appears on the left. The initializer still returns `nil` for overlapping partitions.
- When restoring a bipartite matching, a missing, unlisted or already matched source now skips the destination lookup.
- Pass a lazy or single-pass sequence to `MatchingResult(matchingEdges:in:)`. Use `[]` for an empty selection previously written as `.init()`.
- Check a saved bipartite matching with `matching.verify(in:)` when edge descriptors conform to `Equatable`. Only the vertices need to be hashable. The two partitions and outgoing edges suffice, even without a separate vertex list.
- Define custom arrowheads with `GraphArrowhead(shaftEnd:path:)`. Existing presets are now static constants on a struct. Add a `default` branch to switches over `GraphArrowhead` to handle custom values.

### Added

- Count hops between all pairs with `shortestPathsForAllPairs()`, `lazy.shortestPathsForAllPairs()` or `lazy.shortestDistancesForAllPairs()`.
- Build the default depth-first tree with `searchTree(from:)`. Use `searchForest(fromAnyOf:)` or `flowField(toward:)` to find the nearest source or destination by hop count.
- Use `graph.search(fromAnyOf: starts)` for lazy breadth-first visits with the nearest source and hop count at each vertex.
- Choose a closest destination on bound tied routes with `closestVertex(where:)`, `shortestDistance(where:)` or `shortestPath(where:)`. Inspect the alternatives with `predecessorSubgraph(to:)`.
- Use `graph.lazy` to filter and map tied shortest paths, components, maximal cliques and all-pairs rows on demand. For example, `graph.lazy.allShortestPaths(from: a, to: b).filter(isOpen).prefix(2)` stops after the second match.
- Count minimum-cost routes with `shortestPathCount(from:to:using: .backtrackingDijkstra())` or pass a configured Dijkstra search with `recordingAllPredecessors()`.
- Report a saved shortest-path row’s outcome with `SingleSourceShortestPaths(source:distances:predecessors:status:)`. Check `row.status` to distinguish a negative cycle from an interrupted search.
- Check whether a root reaches every vertex along outgoing edges with `graph.canReachAll(from: root)` or supply a traversal with `using:`.
- Bind saved tied routes to the original graph with `saved.bound(to: roads)` to count and enumerate alternatives without passing the graph again.
- Call `search.shortestPathCount(from:to:in:)` or `search.recordingAllPredecessors().shortestPaths(from:in:)` directly on a configured breadth-first search. Both calls keep any observers attached to the strategy.
- Use `UInt128` weights directly with Dijkstra and other nonnegative searches where Swift 6 provides the type. For `Int128` costs known to be nonnegative, use `.nonnegative(.value)`.
- Generate scale-free graphs with any `MutableGraph` with hashable vertices. Preferential attachment now counts the edges it adds without querying the graph for degrees.
- Prepare and restore contraction hierarchies from a vertex list and outgoing edges. `InlineGraph` and `LazyIncidenceGraph.withVertices(_:)` can now answer repeated shortest-path queries without a separate incoming edge index.
- Stream maximal cliques from your own `MaximalCliqueSequenceAlgorithm` in Core with `strategy.maximalCliques(in: graph)`. Enable Advanced for Bron–Kerbosch and the graph’s clique queries.
- Check `isTree()` from a vertex list and outgoing rows. The built-in DFS and BFS checks can work with single-pass inputs. A custom `TreePropertyAlgorithm` can supply its own vertex domain.
- Index trees and forests with a vertex list and outgoing rows using `rooted(at:)` and `rootedForest()`. Undirected graphs also support `tree()` and `forest()` without a separate edge list.
- Check Euler’s planar edge bound from a vertex list and outgoing rows with `satisfiesPlanarEdgeBound()`. The count-only shortcut still requires an edge list.
- Fill a fresh property map in one expression with `map.updating { ... }`. The closure receives mutable access and can throw.
- Use `GridGraph.Directions` to name a grid’s allowed moves or to iterate a preset such as `GridGraph.Directions.orthogonal`.
- Count hops to the nearest match with `shortestDistance(from:until:storingIn:)` or `shortestDistance(fromAnyOf:until:storingIn:)`. A caller-owned map supports vertices without equality or hashing.
- Count hops to the nearest matching vertex with `shortestDistance(from:until:)` or `shortestDistance(fromAnyOf:until:)`. Both stop at the first match, even on a graph with stored weights.
- Read a saved coloring’s `orderedVertices` to list every vertex in result order, including those left without a color.
- Check that a saved path still uses live edges with `try path.verify(in: graph)` in Core. A missing step throws `VerificationError.invalidPath`.
- Check a saved coloring against updated conflicts in Core with `coloring.verify(in:)`. Each vertex needs a color and each edge must join different colors.
- Build a maximum flow from a saved source-to-sink cut with `MaximumFlowResult(edgeFlows:residualCapacities:cut:)`. It reuses the cut’s membership index.
- Inspect saturated pipes with `flow.saturatedEdges(in:)` on graphs without an edge list. A vertex list and outgoing rows preserve repeated pipes in a saved flow.
- Rebuild a saved flow’s residual graph with `flow.residualGraph(in:)` on any incidence graph, including lazy graphs without vertex or edge lists.
- Verify a saved maximum flow on a network that lists vertices and supplies outgoing edges, even without a separate edge list. Filters that split an undirected pair preserve both directed loop incidences.
- Check either direction of a selected pair with `matching.contains(edge: incidence)` even when the input edge has no equality test. On both matching results, this and `contains(vertex:)` use the saved indexes.
- Restore a matching without a bipartition using `GeneralMatchingResult(matchingEdges:in:)`. It returns `nil` for overlapping pairs, loops or missing endpoints.
- Check a saved bipartite matching with `matching.verify(in:)` or an integer maximum flow with `flow.verify(in:from:to:capacity:)` without enabling Optimization. Inside `withTaskCancellation`, checking the saved matching stops at the partition lookup that cancels the task.
- Stream maximal cliques from your own `MaximalCliqueSequenceAlgorithm` in Core with `strategy.maximalCliques(in: graph)`. Enable Advanced for Bron–Kerbosch and the graph’s clique queries. Inside `withTaskCancellation`, the default collector stops between members of a clique as well as between cliques.
- In GraphsSwiftUI, use `.graphArrowhead(.hollowTriangle)` for UML inheritance and `.graphArrowhead(.hollowDiamond)` for aggregation. Use `.hollowCircle` for provided interfaces and `.halfCircle` for required interfaces.

### Fixed

- On a one-vertex graph, `canReachAll(from:using:)` now honors traversal budgets and observers. A traversal that stops before visiting the root returns `false`.
- Weak connectivity now checks the graph’s links even when the initial traversal visits no vertices.
- Weak connectivity now recognizes one-way links selected by a filter on a single-pass undirected graph. A custom traversal can leave rows unexpanded without hiding those links.
- Filtering a custom undirected graph with only outgoing rows no longer pairs two parallel edges pointing in the same direction.
- With `withTaskCancellation`, VF2 and Weisfeiler–Lehman discard interrupted vertex mappings and label tables before returning them or notifying observers.
- With `withTaskCancellation`, backtracking Dijkstra now discards the paths if hashing the destination cancels the task during the final cost lookup.
- Inside `withTaskCancellation`, Blossom now stops building its vertex and partner indexes when a vertex cancels the task and returns an empty matching.
- In `withTaskCancellation`, Hopcroft–Karp and Hungarian assignment now stop and return an empty matching if a vertex cancels the task while building the result.
- When a task is cancelled while reading an undirected row or degree, `withTaskCancellation` stops before opening the other direction.
- Inside `withTaskCancellation`, greedy and sequential coloring no longer hash or compare a color when reading it from your map cancels the task.
- A saved topological order with a cycle witness now fails `isValid` and cannot produce a DAG view or generations, even if `hasCycle` was left at its default of `false`.
- When checking a bipartition, topological order or cycle, reject an edge whose source is missing or disagrees with its outgoing row before reading the destination.
- Inside `withTaskCancellation`, restoring a saved bipartite matching stops when indexing partners or unmatched vertices cancels the task.
- When Analysis is disabled, completing a coloring strategy now shows coloring and observation methods. Naming the strategy or selecting one of its events points to the missing trait.
- When Analysis is disabled, ordering vertices, adjusting Louvain communities and choosing a coloring order now point to the missing trait even on graphs that list only outgoing edges.
- The compiler now points to the `SpecializedStorage` trait when you construct a binary edge store or index a CSR, COO or binary store without enabling it.
- When you use a saved topological order to group vertices, find the longest path or remove redundant edges, the compiler now tells you if you need to enable `Connectivity`.
- When a coloring map or result uses a custom palette, the compiler now points from the integer shorthand to the matching strategy initializer, such as `DSatur()`.
- On filtered undirected views with single-pass rows and vertices that do not conform to `Hashable`, `degree(of:)` and `isLeaf(_:)` now count the incidences at the queried vertex even when checking symmetry consumes its row.
- A computed property or an outgoing edge sort between two filters now preserves weak component labels on single-pass inputs. Both filters must accept the same direction of a link.
- When labeling weak components with `graph.connectedComponents(storingIn:)`, an undirected view reads each underlying row once. A one-way edge filter still connects the two endpoints.
- Parallel edges with the same label now print in a consistent order in flow results. Distance tables also break ties between identical vertex labels.
- Printing a `GraphColoring` groups vertices in one pass. Distinct colors with the same label now print in a consistent order.
- When checking a saved bipartite matching, reject offers with a missing source or in the wrong outgoing row before reading their destination.
- On an undirected network, `flow.isCutEdge(_:)` and `flow.minimumCut.isCutEdge(_:)` now recognize a crossing road from either end. Built-in maximum-flow strategies still list each crossing once toward the sink in `flow.cutEdges`.
- Stop checking a saved maximum flow when a balance or cut-edge lookup cancels the task inside `withTaskCancellation`.
- Inside `withTaskCancellation`, checking a saved undirected flow stops before asking the graph for an edge identity if reading the saved amount cancels the task.
- Checking a saved maximum flow now throws `VerificationError.invalidFlow` if one undirected edge carries positive flow in both directions. Distinct parallel edges can still carry flow in opposite directions.
- When checking a saved matching, stop the cover search on task cancellation inside `withTaskCancellation` or as soon as an augmenting path proves the matching can grow.
- When a saved endpoint lookup cancels a task inside `withTaskCancellation`, `matching.verify(in:)` stops before comparing the offer.

### Performance

- A saved path on a storage-backed adjacency list can reuse an indexed vertex listing without building a set of stops or scanning unrelated vertices.
- Checking a saved path on a storage-backed adjacency list skips incidence scans even through reversals, computed properties, bipartitions and task cancellation.
- Core builds carry less code for weighted search and component observer diagnostics.
- When Optimization is off, maximum-flow observer diagnostics add less code to the executable.
- When Optimization is off, matching observer diagnostics add less code to the executable.
- Isomorphism searches with `matchingEdges` try unclaimed parallel edges first, avoiding repeated comparisons when the same labels arrive in a different order.
- On an undirected row filtered by direction, `isIsolated(_:)` stops at the first road visible in either direction, even when the row is single-pass.
- On indexed rooted trees and forests, `ancestorIndex()` and `pathSumIndex(using:)` reuse the saved parent links without reading endpoints from the original graph.
- On indexed rooted trees and forests, `parent(of:)`, `ancestors(of:)` and `children(of:)` now use the saved traversal order. Each step takes constant time after the initial lookup.
- On indexed rooted forests, `roots()` takes constant time per component. On an indexed rooted tree or subtree it reads the single saved root.
- `tabulating(_:_:)` can reuse a fresh map's storage on the first write. For an explicitly `borrowing` parameter, call `(copy seed).tabulating(…)`.
- `GraphPath.verify(in:)` skips grouping for paths with distinct vertices and indexes repeated departures by edge when descriptors are hashable.
- Checking a saved maximum flow now rejects identical terminals before reading the graph and stops checking cut membership when a lookup cancels the task inside `withTaskCancellation`.
- When some left vertices are unmatched, the cover search stores one neighbor per distinct pair. Verification still checks the exact selected edge among parallel offers.
- Verify a saved matching that covers every left vertex using extra space proportional to the vertex count, even with many parallel offers.

## [0.14.0](https://github.com/tevelee/swift-graphs/releases/tag/0.14.0) - 2026-12-28 — Multi-source routes, reusable results and lazy graph algorithms

Which depot can reach an open clinic or hospital first? Swift Graphs 0.14 lets you choose both ends of a route in one search. Here the two roads from South take five minutes together, beating either direct trip from North.

```swift
import Graphs

let roads = WeightedGraph<String, UInt> {
    ("North", "Clinic", 12)
    ("North", "Hospital", 9)
    ("South", "Park", 2)
    ("Park", "Clinic", 3)
}
let destinations: Set<String> = ["Clinic", "Hospital"]
let route = roads.shortestPath(
    fromAnyOf: ["North", "South"],
    until: destinations.contains,
    weight: .value
)
print(route?.vertices ?? [])  // ["South", "Park", "Clinic"]
```

Omit `weight:` to minimize hops. If the destinations stay fixed and the starting points keep changing, [reuse a flow field](https://github.com/tevelee/swift-graphs/blob/0.14.0/Sources/Graphs/Graphs.docc/Concepts/ReusingResults.md#route-passengers-to-the-nearest-exit) to share one reverse search.

**Upgrading from 0.13**

This release includes source-breaking changes. Check generic helpers that read `graph[edge]` even if they still compile. In a helper constrained to both `EdgePropertyGraph` and `EdgeValuedGraph`, that expression now prefers the named properties. Use `graph.costs(.value)[edge]` for the stored value. The [migration guide](https://github.com/tevelee/swift-graphs/blob/0.14.0/Sources/Graphs/Graphs.docc/Migration.md#update-from-013) covers the replacements below, changes to generic constraints and when to rebuild clients.

### Changed

- On Swift 6.2 and later, property bags, `AdjacencyList`, `BipartiteAdjacencyList` and `AdjacencyMatrix` lose their `Sendable` conformance because properties can hold mutable references. Share a topology snapshot or [copy selected values](https://github.com/tevelee/swift-graphs/blob/0.14.0/Sources/Graphs/Graphs.docc/Migration.md#share-selected-values-from-an-adjacency-graph). Add `P.Value: Sendable` when sharing a generic property value.
- Wrap a signed cost reader in `.nonnegative`, as in `.nonnegative(.value(\.minutes))`. This replaces `.nonnegativeEdge`, `.nonnegativeValue` and `.nonnegativeProperty`. Use it only when every cost is nonnegative.
- Choose `.hungarian(minimizing: cost)` or `.hungarian(maximizing: score)` in place of the two-step `.hungarian()` factory. Both maximize the number of pairs first.
- Pair graphs with `left.products(with: right)`, then call `cartesian()`, `tensor()`, `strong()` or `lexicographic()`. These replace the four individual product methods.
- Move Eulerian and Hamiltonian queries under `graph.eulerian` and `graph.hamiltonian`. For example, use `graph.eulerian.hasCycle()` or, with Advanced enabled, `graph.hamiltonian.path(from: start, to: end)`.
- Replace `makeVertexPropertyMap()` and `makeEdgePropertyMap()` with `makeVertexMap()` and `makeEdgeMap()`. Omit `default:` to start with empty typed property containers.
- `MultiSourceSearchAlgorithm` now requires only `search(fromAnyOf:in:observation:)`. Declare `SearchAlgorithm` or `ShortestDistancesAlgorithm` separately for single-source operations. The multi-source distance writer with an `inout` map returns a completion flag that callers can ignore.
- Indexed and spanning trees and forests, mirrored binary forests and matching results that preserve a declared bipartition now default to Hopcroft–Karp. Request `maximumMatching(using: .blossom())` for the general result.
- Graph products with topologically ordered factors, `LadderGraph`, `HypercubeGraph` and `CompleteBipartiteGraph` supply topological orders. If a distance query now warns, use `checkedShortestDistances(from:weight:)` for a checked row or select Dijkstra explicitly to keep the previous behavior.

### Added

**Routes and saved results**

- Use `shortestPath(fromAnyOf:until:)` or `shortestDistance(fromAnyOf:until:weight:)` to reach a matching destination. For a fixed destination, ask for the minimum cost with `shortestDistance(fromAnyOf:to:weight:)` or the fewest hops with `unweightedDistance(fromAnyOf:to:)`.
- Ask a `FlowField` for `path(from:)` or `nextEdge(from:)` to distinguish parallel services. Group starting points by distance with `starts.grouped(by: field)`.
- Find the nearest match on bound paths, a saved distance row or a result with all optimal predecessors using `closestVertex(where:)` and `shortestDistance(where:)`. Check reachability with `hasPath(to:)` on saved paths.
- After `recordingAllPredecessors()`, read every optimal incoming edge from `predecessorMap`, reconstruct one nearest route or count ties with `pathCount(to:in:)` without enumerating paths. Bound paths expose their source and both saved maps.
- Derive radius, diameter, center and periphery from `table.eccentricities()`. Use saved distance rows, eccentricities, centrality scores, colorings, partitions, matchings and flows as read-only property maps. For example, `workers.map(matching)` preserves roster order and `stops.compactMap(row)` skips missing distances.
- Reset indexed and grid maps with `fill(with:)`, read their values in storage order and clear a dictionary property map with `removeAll(keepingCapacity:)`. Share dictionary overrides and saved path maps across tasks when their contents are `Sendable`. Rebuild clients for the new `OverriddenPropertyMap` and `SavedPathMap` return types.
- Dial and 0–1 BFS read bounded `BinaryInteger` edge values such as `UInt8` and return `Int` distances.
- Construct a reusable Lifelong Planning A* strategy with `LPAStar(weight:heuristic:)`.

**Algorithms on more graphs**

- A vertex list and outgoing edges now suffice for Bellman–Ford, Kosaraju, union-find cycle checks, Kruskal, Borůvka, Louvain, eigenvector centrality and vertex ordering. Planarity decisions can work from an edge list and endpoints alone.
- Iterate accepted edges with `graph.spanningTreeEdges(using: .boruvka())`. Each iterator weighs all edges on its first request and resumes the merge round on the next. Prim also works with edge descriptors that lack equality.
- Check and reuse a saved topological order with `order.acyclicView(in: graph)`. Build an `IndexedRootedTree(root:edges:in:)` from the parent edges of a custom search. Pass `vertexOrder:` when building complete shortest-path results from single-pass vertex lists.
- Query `DisjointSets.componentSize(containing:)` or save a partition with `partition()`. Component and community results reuse a partition’s index. Saved strong components can build a condensation without enabling Connectivity.
- Write partners with `maximumMatching(storingPartnersIn:)` on general graphs, check individual matches and read selected partners through `AdjacencyGraph`.
- Count unordered pairs with `.betweenness(isDirected: false).unnormalized()` and implement custom PageRank strategies with a score writer alone.
- Type `.cases().` inside `observing` to see selectors for the current algorithm. Shared selectors include `.vertexFinished`, `.edgeNotRelaxed`, `.colorAssigned` and `.componentFinished`. Observe proposed steps in lazy depth-first path searches and send events with transferable payloads to other tasks.

**Graph views, storage and diagrams**

- Read neighbors through `AdjacencyGraph` on lazy graphs and trees, grid snapshots, indexed and spanning results, products, complements, state expansions and incidence views. Traverse incoming edges of a complement without building an index.
- Collect parallel edges with `edges(from:to:)` on incidence graphs with equatable vertices. Check `contains(edge:)` on graphs listing equatable edges.
- Read stored vertex values through views with `VertexValuedGraph` and `storedValue(of:)`. Preserve stored values with `KeyedGraph(copying: view)` or choose values with `KeyedGraph(streets, vertexValue: name, weight: .property(Minutes.self))`. Use `graph[key, default: 0] += 1` to insert a missing vertex on its first edit.
- Use `addVertex(to:configure:)` to configure a vertex when choosing its bipartite partition. Batches that add edges by label require writable edge properties only when they configure edges. Edit partitions and binary child positions through computed property views. Append random models to existing mutable graphs and insert custom inline edges without requiring equality.
- Specify both descriptors in `EdgeValuedGraph<Vertex, Edge>` and `RandomGraphConstructible<Vertex, Edge>`. Inline and weighted graph literals now infer optional endpoints from the declared types.
- Share lazy grid, graph family, product and undirected sequences when their inputs support transfer. Worker tasks can also return `Vertex` rows for an `InlineGraph`.
- In GraphsSwiftUI, clustered diagrams expose visible neighbors, edge values, projected costs and, on bidirectional graphs, incoming edges and reversal. Custom layouts can use clustered vertices. Pass a `VertexPartition` directly to `graphClusters(by:padding:_:)`.

### Fixed

- A search observer can read settled results without restarting the search or trapping. Temporary misses inside observers no longer replace final answers in memoized searches, computed property maps or projected edge costs.
- Multi-source traversals can reach a shared junction again from a later root on single-pass graphs. Inorder DFS preserves binary child positions and Kosaraju reuses undirected rows.
- Saved predecessor trees preserve single-pass vertex order. Critical paths and transitive reductions keep incoming edges and edge order through reversed and sorted selections.
- With task cancellation enabled, filters, sorts, products, snapshots and indexes stop at interrupted reads. Interrupted iterators stay empty across tasks. Memoized rows can resume single-pass input on retry, including an edge that triggered cancellation.
- Cancellation during a traversal rule, cost comparison or predecessor lookup stops further rules, events or writes for the interrupted step. Cancelled route counts return `nil`, leaving zero for unreachable destinations. Matching, flow, partition and cycle checks preserve cancellation errors.
- A zero-hop query with `unweightedDistance(from:to:storingIn:)` writes zero to a shared map even when passed without `&`.
- Vertex filters use the stored vertex key even when an equal query has a different spelling. Vertex-only filters on symmetric undirected graphs preserve both directions of retained edges. Selecting by identity rejects foreign matching edges.
- Repeated vertex listings no longer inflate cuts, community weights, quotient edges or planarity bounds. Contraction hierarchies and Hamiltonian checks count each vertex once. Undirected flow results preserve reverse flow and parallel saturated edges.
- Centrality rankings reject NaN scores and keep normalized scores finite when a reciprocal overflows. Drawing observers distinguish an invalid custom embedding from a nonplanar graph.
- Strict DOT export throws when it would merge edges. Use `.dot()` to preserve parallel edges and `label` to display a weight without overwriting a stored `value`. GraphML imports respect explicit values before defaults and preserve leading U+FEFF in CDATA on Linux.
- Reuse `.dag()` across shortest and longest paths. Save `.bellmanFord()`, `.spfa()` and `.yen()` without spelling out `weight: .value`. Enabling Routing no longer makes `Distance` ambiguous on observed BFS and Dijkstra strategies.
- Pass `tree.isLeaf` directly to `filter` on a rooted tree or forest with incoming edges.
- Code completion limits event selectors and strategy suggestions to the query at hand. Diagnostics identify missing package traits and suggest alternatives for missing vertex lists, incoming edges and cost readers.

### Performance

- Nearest-source and bounded BFS queries skip the destination’s successors when possible. Observers still receive the complete visit. A zero work limit skips source setup.
- Grid edge membership takes constant time. Built-in graph families check endpoints directly and avoid intermediate overflow on large graphs. Sparse vertex selections keep their membership indexes through filters and cancellation views.
- A saved maximum flow answers `isCutEdge(_:)` in expected constant time. Matching and structural verification avoid repeated scans of unindexed endpoints. A quotient stops scanning vertices after the last assigned source.
- Property-map extrema read each value once. In-place field edits reuse the record they read. JSON, DOT and GraphML imports write matching properties together and skip records without matches.

## [0.13.0](https://github.com/tevelee/swift-graphs/releases/tag/0.13.0) - 2026-12-26 — SwiftUI graph diagrams, shortest paths and route planning

Swift Graphs 0.13 adds interactive SwiftUI diagrams, lazy shortest paths and routes through required stops. You can now ask for the fastest route that visits every customer and returns to the depot.

```swift
import Graphs

let streets = WeightedGraph<String, UInt> {
    ("Depot", "Bakery", 7)
    ("Depot", "Park", 6)
    ("Bakery", "Park", 5)
    ("Park", "Bakery", 4)
    ("Bakery", "Depot", 7)
    ("Park", "Depot", 6)
}
let round = streets.shortestRoute(from: "Depot", to: "Depot", visiting: ["Bakery", "Park"], weight: .value)
print(round?.stops ?? [])  // ["Depot", "Park", "Bakery", "Depot"]
print(round?.cost ?? 0)    // 17
```

**Upgrading from 0.12**

Rename `Path` to `GraphPath`. If you relied on `adjacentVertices(of:)` to include incoming edges, switch to `weakNeighbors(of:)`. See the [migration guide](https://github.com/tevelee/swift-graphs/blob/0.13.0/Sources/Graphs/Graphs.docc/Migration.md#update-from-012) for the other API changes and the traits you need when you opt out of the defaults.

### Added

- Display and edit graphs with the optional [GraphsSwiftUI](https://github.com/tevelee/swift-graphs/blob/0.13.0/Examples/GraphDiagrams.md) product. Start with `GraphDiagram(streets)`, customize vertices and edges, or try selection, zoom and undo in [DiagramStudio](https://github.com/tevelee/swift-graphs/blob/0.13.0/Examples/README.md#explore-diagrams-on-macos).
- Stream equally short paths with `shortestPathSequence(from:to:)`. Pass `weight:` to minimize cost, or omit it to minimize hops. Use `allShortestPaths(from:until:)` to find every minimum-hop route to the nearest matching vertices.
- Plan a route with `shortestRoute(from:to:visiting:weight:)`. The default strategy finds the optimal order for up to 12 distinct stops and uses a two-opt heuristic for longer lists. Omit the destination to let the algorithm choose the last stop.
- Build an `InlineGraph` or `WeightedGraph` from a dictionary literal, a graph view or single-pass sequences. You can also transform, compare and serialize keyed graphs.
- Look up edges by their endpoints across graphs and views. On a keyed graph, update the first matching edge or remove all matches.
- Check reachability with `hasPath(from:to:)`. On a directed graph, use `edgesBreakingCycles()` to find edges whose removal breaks every cycle.
- Read `minimumCut` from a maximum flow without rerunning the algorithm. Share the residual graph across tasks when its vertices, edges and capacities are `Sendable`.
- Share saved shortest paths bound to their original graph across tasks when both are `Sendable`.
- Use stored edge weights for single-source and multi-source searches, reuse costs across graph views and write results directly into dictionary property maps.
- Share `GraphFormatter`, `JSONFormat` and `GraphMLFormat` between tasks, even when each task works with its own non-Sendable graph.
- Observe color assignments across all four coloring strategies with `.colorAssigned`.

### Changed

- Queries take their names from their results, such as `coloring()` and `cliques()`. Strategy types match their factories, and names ending in `Algorithm` identify protocols.
- `Path` is now `GraphPath`. Search visits return optional paths that include the source. Hop counts and depths use `Int`.
- `adjacentVertices(of:)` follows outgoing edges and lists a neighbor once per parallel edge. Use `weakNeighbors(of:)` for distinct neighbors in both directions.
- Dijkstra and related shortcuts require a `NonnegativeWeight` such as `UInt`. For signed values you know are nonnegative, use `.nonnegative(…)`. Use Bellman–Ford when weights can be negative.
- Use `.infinite` for an unreachable distance and `nil` for a missing entry. Check `isComplete` on distance rows, centrality rankings and eccentricity results. On saved shortest paths, `status` distinguishes an interruption from a negative cycle.
- Spanning trees and forests remain available when the sum of their weights overflows. Their `totalWeight` is now optional.
- Adding an edge to a `WeightedGraph` creates missing endpoints. Use `NoValue` for absent keyed data and `addVertex(_:)` for isolated keys.
- `LazyIncidenceGraph` accepts sequences of neighbors and edges, including `graph.successors` and filtered rows. Generic functions that index rows or call `materialize(from:using:)` may need to specify `Edges: Collection`.
- Graph queries return `UniqueElements` or arrays in place of `OrderedSet`. Wrap the result in a set for set algebra.
- JSON, DOT and GraphML exports throw if two vertices share a serialized identifier or an edge names an undeclared vertex. `SerializationError.localizedDescription` explains the failure. DOT and GraphML report malformed text for a supported value type as `.invalidFormat`.
- Handle future event cases with `@unknown default` when switching over algorithm events.
- Custom edge stores must report displaced edges. Custom distance strategies must write into the supplied map and report whether the row is complete.
- On Swift 6.2 and later, graph products, complements and state expansion use the default `DerivedGraphs` trait. Planarity also has its own default trait. Dirac’s and Ore’s tests require the opt-in `Advanced` trait.

### Fixed

- Graph copies and `weakNeighborIndex()` read each distinct vertex once. Copying, materializing or exporting a graph preserves edges from single-pass inputs.
- Filtered and induced views skip hidden endpoints in `edges(from:to:)` without consuming a row. On filtered undirected views, `weakNeighbors(of:)`, `isIsolated(vertex:)` and `coloring(storingIn:)` retain one-way connections.
- Repeated vertices no longer inflate incoming edge counts, distort graph diameter or cause false cycles in topological sorts. A complement lists each missing ordered pair once and reads the vertex listing once when printed.
- Bipartite views call the partition closure once per distinct vertex. `verifyBipartition(left:right:)` accepts repeated vertices in the graph listing while still rejecting duplicate assignments.
- Coloring respects assignment order, colors each hashable vertex at most once and leaves vertices uncolored when a palette runs out. `.largestDegreeFirst()` uses the same degree for every occurrence of a vertex, even with single-pass rows.
- Louvain joins whole communities when that improves modularity.
- An explicit destination takes precedence over a strategy’s default search goal. Omitting the observer calls the same point-to-point search as passing `nil`.
- Weighted searches handle decimal rounding more reliably, including cycles whose total cost is zero.
- With `withTaskCancellation`, interrupted searches and graph views stop reading edges sooner. Indexes and vertex orders discard partial results.
- Flows use undirected edges in either direction and count parallel edges separately. Minimum cuts and Prim’s spanning trees account for incoming edges on directed graphs.
- Local edits to computed properties persist, including assignments of `nil`. Removing a key through a dictionary property map no longer evaluates its fallback.
- `GraphDiagram` displays each vertex once and keeps parallel edges separate. Vertex snapping compiles on Xcode 16.2. `GraphClusterProjection` groups each vertex once and preserves visible rows when looking up hidden members or summaries.
- JSON, DOT and GraphML preserve keyed vertex values through filtered and reversed views. Imports roll back if the destination would merge or replace edges.
- JSON imports preserve byte order marks inside UTF-16 and UTF-32 strings and reject incomplete code units. GraphML imports on Apple platforms preserve byte order marks in identifiers, property values and defaults.
- GraphML imports reject unrelated XML documents before adding vertices or edges. Vertex and edge properties stay separate, stored values respect declared key names and exports reject conflicting properties.
- `@VertexField` and `@EdgeField` offer fix-its at the declaration. Compiler messages suggest missing search goals and explain when a lazy graph needs a vertex list.

### Performance

- Adjacency lists and matrices support faster traversal and edits. Vertex and edge indexes retain expected constant-time lookups after removals.
- Projected distance rows load one source at a time. Selecting a few vertices from an indexed graph no longer requires scanning every vertex.
- Property maps and adjacency matrices can reuse collection storage during in-place edits on Swift 6.2 and later. Sorting reads each property once per element.
- Shortest paths, centrality, minimum cuts, cycle breaking and isomorphism checks are faster on large or sparse graphs. Breaking cycles on a graph with 32,000 vertices and 128,000 edges took 3 seconds, down from 40.
- Builds with disabled traits keep the compiler messages that explain how to enable them and link fewer unused functions.
- Swift 6.3 clients can ship smaller executables. The [benchmark guide](https://github.com/tevelee/swift-graphs/blob/0.13.0/Benchmarks/README.md#reducing-the-size-of-a-standalone-executable) explains how to measure the difference.

## [0.12.0](https://github.com/tevelee/swift-graphs/releases/tag/0.12.0) - 2026-12-19 — Binary trees, reusable search goals and graph indexes

Rebuild binary clients when you upgrade. The [migration guide](https://github.com/tevelee/swift-graphs/blob/0.12.0/Sources/Graphs/Graphs.docc/Migration.md) covers the changes below.

### Changed

- A generic helper that also supports 0.11.0 may need the concrete strategy type, such as `DijkstraSearch<Network, UInt>(weight: .value)`.
- The default setters of `MutableBinaryIncidenceGraph` keep a child that is already there and return `nil`. Implement `setLeftNeighbor(of:to:)` and `setRightNeighbor(of:to:)` if your graph can replace a child.
- Contraction hierarchies have a new snapshot format. Restore an older snapshot with `ContractionHierarchy.restore(from:graph:weight:)` and the original graph and costs, then save the result.

### Added

- Stop a search at a condition with `.until`, as in `.dijkstra(weight: .value).until { $0 == "Depot" }`. Reuse the goal with `shortestDistance` or `shortestPath` from any starting point.
- Describe a binary tree on demand with `LazyBinaryTree`, and index part of it with `indexed(throughDepth:)`.
- Find a vertex by its turns with `descendant(at: [.left, .right])`. Flip a tree with `mirrored()` and read it in order with `inorder()`.
- Search backward with `indexingIncomingEdges()`, which keeps the original edge descriptors.
- Build a `vertexIndex()` or `edgeIndex()` once and create independent property maps from it.

### Fixed

- Views, searches and algorithms work on graphs whose sequences can be read only once. Memoized, filtered, sorted and reversed views share that single pass.
- A cancelled task stops more algorithms and views, and their partial results are discarded instead of cached.
- Older contraction hierarchy snapshots recover shortcuts that they were missing.
- Parallel edges stay distinct in matchings, undirected views, cycles and Eulerian trails.
- An undirected view of an undirected view no longer turns a single edge into a cycle.
- Graph products keep listing valid moves after an edge is removed.
- Bipartitions, topological orders and isomorphism searches reject a graph that lists the same vertex twice.
- Path counts that do not fit the number type return `nil`.
- Yen's algorithm returns the path without edges when the source is the destination.

### Performance

- D\* Lite and LPA\* skip repairs that cannot change the route, and no longer do quadratic work on parallel edges.
- Dijkstra's algorithm skips outdated heap entries and repeated distance reads.
- Closeness, betweenness, PageRank and Johnson reuse indexed rows across sources.
- Memoized graphs answer repeated lookups without a dictionary, and sorted selections skip an index that they do not need.
- Kruskal's algorithm stops as soon as the graph is connected.
- Updating a property in a dictionary map changes it in place.

## [0.11.0](https://github.com/tevelee/swift-graphs/releases/tag/0.11.0) - 2026-12-16 — Trees, forests and route planning

This release breaks source compatibility. The [migration guide](https://github.com/tevelee/swift-graphs/blob/0.11.0/Sources/Graphs/Graphs.docc/Migration.md) lists the replacements for calls and custom strategies.

### Changed

- `minimumSpanningTree` returns `nil` when the graph is not connected. Use `minimumSpanningForest` to cover every component.
- `Tree` no longer promises a root. Use `RootedTree` if you read `root`. The former `RootedTree<Base>` is `IndexedRootedTree<Base>`.
- `.depthLimitedDFS(maxDepth: n)` is `.dfs().withinDepth(n, revisiting: .whenShallower)`.
- Traversal rules use `.allowing` and `.excluding` in place of `.applying`.
- Strategies take `weight:` and `capacity:` in place of `edgeWeight:` and `capacityCost:`.
- `transpose()` is `reversed()`, `isBipartiteSimple()` is `isBipartite()`, `PetersonGraph` is `PetersenGraph` and `distance(of:)` is `distance(to:)`.
- `BFSTraversal` is `BFSSearch`, `DFSTraversal` is `DFSOrderedSearch`, `YenShortestPath` is `Yen` and `MinCostFlow` types start with `MinimumCostFlow`.
- `.leftRight()` replaces `.boyerMyrvold()` and `.hopcroftTarjan()`, which ran the same algorithm.
- A breadth-first visit reports its distance as an `Int`.
- Check `isComplete` before you treat a missing distance as proof that no route exists. A budget or cancellation can end a search early.
- Specialist route planning needs the new `Routing` trait: `traits: [.defaults, "Routing"]`. Toolchains before Swift 6.2 include every feature.
- Declare Swift Algorithms and Swift Numerics in your own package if you import them. The library no longer brings them in.

### Added

- Find the nearest of several origins for every vertex with `searchForest(fromAnyOf:using:)`, and select one tree with `tree(containing:)`.
- Keep every tied route with `recordingAllPredecessors()`, then list them with `allPaths(to:in:)`. Count ties with `shortestPathCount` or read them one at a time with `shortestPathSequence`.
- Navigate hierarchies with the `Forest`, `RootedForest` and `RootedTree` protocols, `children(of:)`, `parent(of:)` and `ancestors(of:)`. `LazyTree` creates children on demand.
- Fold values over subtrees, and find the lowest common ancestor or the sum of distances from every vertex.
- Find the vertices that every route must pass through with `dominatorTree`, or `dominatorForest` for several entrances.
- Pass values along in topological order with `propagate`, count paths with `pathCounts`, and list every critical path.
- Select part of a graph with `induced`, `retainingEdges` and spanning subgraphs.
- Measure a graph with `eccentricity`, `diameter`, `radius` and harmonic centrality.
- Search from both ends with `.bidirectionalBFS()`, use `.zeroOneBFS` for weights of 0 and 1, and find widest or minimax paths.
- Model state that changes along the way, such as collected keys, with `expanded(initialState:transition:)`.
- Adjust strategies with modifiers for tie-breaking, vertex order, resolution, clique size, assignment objective and more.
- With the `Routing` trait:
  - follow timetables with time-dependent Dijkstra,
  - weigh several objectives at once with Pareto routes,
  - get a first route quickly and improve it with ARA\*,
  - repair routes after a change with D\* Lite and LPA\*,
  - coordinate several agents with conflict-based search,
  - speed up A\* with landmarks, jump points, IDA\* and Theta\*.
- Leave out the strategy in more calls. Queries without a weight use BFS, and queries with one use Dijkstra.

### Fixed

- Searches from several sources stop when their task is cancelled, and components that were cut short are left out.
- Closeness no longer overflows on large sums.
- A breadth-first search with a budget of zero still finds the source itself.

### Performance

- Clean builds of a pathfinding client take 8.9 s instead of 10.5 s in debug and 19.6 s instead of 23.0 s in release, because only four Swift Collections products are built.
- Ranked paths, tied paths, distance rows, components and cliques can be read one at a time instead of all at once.
- Bipartite checks, breadth-first destinations and Bellman–Ford queries are specialized for your graph type.

## [0.10.0](https://github.com/tevelee/swift-graphs/releases/tag/0.10.0) - 2026-12-13 — Resumable searches, memoized paths and traversal policies

No calls need to change when you upgrade from 0.9.0.

### Changed

- The GraphML, JSON and DOT readers reject more malformed files, such as those with missing endpoints, duplicate vertex IDs, invalid numbers or unterminated comments.

### Added

- Ask one search for several destinations. `search(from:using:).settledPaths()` continues BFS or Dijkstra only as far as each `distance(to:)` needs.
- Cache routes that you read more than once with `paths().memoized(capacity:)`.
- Save the routes to every destination with `shortestPaths(from:using:)`, now also with `.bfs()`.
- Share rules between searches with `TraversalPolicy`, for example `.excluding(["Junction"])`.
- Limit a search by cost with `withinCost`, by hops with `withinHops`, by depth with `withinDepth`, or by the number of expanded vertices.
- Declare weighted edges as tuples and read the stored cost with `.value`. List isolated vertices when you declare an inline graph.
- Combine, project and memoize property maps. Drop cached values with `invalidate(key)` or `invalidate()`.
- Inspect a saved shortest-path tree, and sum costs along a path.
- Read the residual graph, saturated edges and source-to-sink cut from a saved flow.
- Visit neighbors in a stable order with `orderingOutgoingEdges`.
- Declare typed fields with `@VertexField` and `@EdgeField` from the optional [GraphFields package](https://github.com/tevelee/swift-graphs/tree/0.10.0/Macros).

### Fixed

- Shortest-path algorithms handle integer overflow the same way. Dijkstra, A\*, SPFA, Bellman–Ford and contraction hierarchies skip detours that do not fit the number type. Johnson and Floyd–Warshall keep intermediate costs that are out of range.
- Bridges and cut vertices are correct on graphs that lack reverse edges.
- Eigenvector centrality converges on bipartite graphs, and betweenness handles very large numbers of shortest paths.
- Louvain accepts large resolution values.
- Contraction hierarchy paths contain no zero-cost loops.
- GraphML elements are recognized with a namespace prefix, and nested properties stay with their owner.
- DOT files can contain angle brackets in markup comments and attributes.

### Performance

- Saving every route with Dijkstra's algorithm no longer copies the search state for each vertex.
- Betweenness avoids sorting each component, and closeness adds up distances as it finds them.
- DSatur updates its priorities step by step, and smallest-last ordering uses indexed degrees.
- Ordinary builds no longer fetch the property-testing dependency.

## [0.9.0](https://github.com/tevelee/swift-graphs/releases/tag/0.9.0) - 2026-12-13 — Keyed graphs, type-safe path costs and general graph matching

### Changed

- Dijkstra and related strategies accept only weights that cannot be negative. Unsigned values work directly. For a signed value that you know is never negative, use `.nonnegativeEdge(\.minutes)`, which stops the program if it reads a negative one. If weights can be negative, use Bellman–Ford.

### Added

- Build a graph from your own IDs with `KeyedGraph`.
- Read costs with `.property(\.minutes)`, `.value` or `.unit`. Estimate grid distances for A\* with `.manhattanDistance(to:)`.
- Call `shortestPath(from:to:)` without a strategy to find the route with the fewest edges.
- Find the largest matching in any graph with `maximumMatching(using: .blossom())`, and the cheapest bipartite one with `.hungarian`.
- Work with dependencies: show a cycle with `findCycle`, group tasks that can run in parallel with `topologicalGenerations`, collapse cycles with `condensation`, remove implied edges with `transitiveReduction`, and find a critical path with `longestPath`.
- Count routes without listing them with `pathCount`.
- Stop an algorithm when its task is cancelled by running it inside `withTaskCancellation`.
- Model complete bipartite graphs with `CompleteGraph(m:n:)`.
- Measure hop distances from several sources in one search.
- Write flows, colors, components, matchings, PageRank scores and distances into maps that you supply.
- Restore vertex and edge properties when you read a saved graph.
- Read in the compiler error which package trait an unavailable feature needs.
- Try [runnable snippets](https://github.com/tevelee/swift-graphs/tree/0.9.0/Snippets) and [three example apps](https://github.com/tevelee/swift-graphs/tree/0.9.0/Examples).

### Fixed

- A\* reopens a vertex when it finds a better route with an inconsistent heuristic.
- Bidirectional Dijkstra includes both endpoints and stops only when no cheaper route is left.
- Long paths no longer overflow the call stack.
- Bellman–Ford follows undirected edges in both directions.
- Hopcroft–Karp finds the largest matching in cases that it missed.
- DSatur, Welsh–Powell and sequential coloring give the two ends of a one-way edge different colors.
- Smallest-last ordering updates degrees as it removes vertices, and Reverse Cuthill–McKee follows edges in both directions.
- Louvain reports the modularity of the partition that it returns.
- Undirected betweenness counts each pair of vertices once.
- Dirac and Ore checks for Hamiltonian cycles count distinct neighbors.
- Bipartite checks reject self-loops.
- Weak components follow edges in both directions.
- Random graph generators create distinct edges and respect probabilities of 0 and 1.
- Communities, cliques, components and minimum cuts come out in the same order on every call.
- Filtered, reversed and undirected views keep edge costs, properties and identity.
- Removing a vertex or edge also removes its properties from an adjacency matrix.
- Grids, complete graphs and hypercubes reject vertices outside their bounds.
- DOT, GraphML and JSON files keep names that need quoting or escaping. The DOT reader accepts files from other tools.

### Performance

- Splitting a bipartite graph into its two sides no longer allocates an array for each vertex.

## [0.8.0](https://github.com/tevelee/swift-graphs/releases/tag/0.8.0) - 2026-12-06 — Pluggable search strategies and caller-owned property maps

### Added

- Write distances into your own map with `shortestDistances(from:storingIn:using:)` and BFS or Dijkstra.
- Decide which edges a search follows from their endpoints with `.bfs().allowingTraversal(canDescend)`.
- Collect reachable vertices with a traversal strategy and its rules.
- Trace an orbit with Floyd's cycle detection or your own strategy. Floyd's needs only an equality check, so vertices do not have to be hashable.
- Read edge weights from a separate property map with `.map(costs)`.
- Combine computed vertex and edge properties with stored ones.

### Performance

- Breadth-first distances are written straight into the vertex map, without a snapshot for each visit.
- Dijkstra's algorithm keeps its distances in the map that you supply.

## [0.7.0](https://github.com/tevelee/swift-graphs/releases/tag/0.7.0) - 2026-12-06 — Sendable graph views and reachability over noncopyable storage

### Added

- Send reversed, undirected and complement views between tasks when the graph itself is `Sendable`. The same applies to breadth-first and depth-first events and to the IDs of matrix and coordinate storage.
- Find reachable vertices in storage that cannot be copied, or in a temporary `Span`, with `reachableVertices(from:forEachSuccessor:)`. A second version starts from several vertices.
- Compute hop distances with a configured search with `unweightedDistances(from:using:)`.
- List the vertices of a lazy graph, including isolated ones, with `withVertices(_:)`.

## [0.6.2](https://github.com/tevelee/swift-graphs/releases/tag/0.6.2) - 2026-12-06

### Added

- Build a graph from your own values with `InlineGraph(vertices:neighbors:)`. It keeps vertex order, isolated vertices and repeated edges.
- Follow a walk that eventually repeats with `Orbit(from:successor:)`. Read where its cycle starts and how long it is, or jump to a distant step.
- Get all the largest cliques with `findCliques().maximumCliques`.

### Fixed

- Bron–Kerbosch ignores self-loops.

### Performance

- Clique searches work with compact vertex indices and still report your vertices.

## [0.6.1](https://github.com/tevelee/swift-graphs/releases/tag/0.6.1) - 2026-12-06

### Added

- Copy a graph with `snapshot()`, or a finite part of a lazy graph with `snapshot(reachableFrom:)`. Both keep the original descriptors and read the outgoing edges of each vertex once.
- Compute values from earlier results in dependency order with `tabulating`, using a dictionary or dense grid storage.
- Find the number of edges to one destination with `unweightedDistance(from:to:)`. The search stops when it gets there.

### Performance

- Listing the outgoing edges of a filtered graph is specialized for your graph type.

## [0.6.0](https://github.com/tevelee/swift-graphs/releases/tag/0.6.0) - 2026-12-05

### Changed

- Typed observations replace visitors. Attach them to a strategy, as in `.dijkstra(weight: .property(\.weight)).observing(.vertexExamined) { … }`. [Observing Algorithms](https://github.com/tevelee/swift-graphs/blob/0.6.0/Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md) shows how they work.

### Added

- Count the edges to every reachable vertex with `unweightedDistances(from:)`, or add up small integer weights with `shortestDistances(from:maximumEdgeWeight:weight:)`. Both can write into a map that you supply.
- Find everything reachable from one or several vertices with `reachableVertices(from:)` and `reachableVertices(fromAnyOf:)`.
- Track components while edges arrive with `DisjointSets`.
- Answer many route queries on one graph with a `contractionHierarchy`, which can be saved with `Codable`.
- Move goods at the lowest cost with `minimumCostFlow`.
- Use ready-made paths, cycles, stars, wheels, ladders, hypercubes, complete bipartite graphs and the Petersen graph.
- Combine two graphs with `cartesianProduct(with:)`, `tensorProduct(with:)`, `strongProduct(with:)` and `lexicographicProduct(with:)`.

### Fixed

- The package builds with Swift 6.1.
- Spanning forests cover every undirected component and keep isolated vertices.
- Strongly connected components are separated correctly.
- Distances and predecessors between all pairs agree with each other.
- Alternative paths keep the order of their edges and their full cost.
- Isomorphism checks compare how many edges connect two vertices.
- Eulerian paths start at a valid vertex and use every edge exactly once.
- Iterative deepening stops when it has seen the whole graph.
- Removing an edge also removes its properties and updates cached rows.
- A strategy runs on the graph that you pass to it.
- Depth-first search reports only the first of several parallel edges as a tree edge.
- A\* reports edges that lead to finished vertices as not relaxed.
- Dijkstra's algorithm reports an edge before it looks up the destination, like the other searches.

### Performance

- Searches share unchanged state between visits. Keeping the previous visit on 4,000 vertices takes 3.95 ms instead of 47 ms with Dijkstra, 2.87 ms instead of 47 ms with A\*, 4.57 ms instead of 46 ms with uniform-cost search, and 8.63 ms instead of 92 ms with DFS.
- Building a path takes time in proportion to its length. A path with 16,000 vertices takes 1.08 ms instead of 90 ms.
- Wide searches use a queue that removes its first element in constant time. A bipartite check on a star with 16,000 vertices takes 1.96 ms instead of 12 ms.

## [0.5.0](https://github.com/tevelee/swift-graphs/releases/tag/0.5.0) - 2026-05-31

### Changed

- With Swift 6.2 and later, only the `Pathfinding` and `Connectivity` traits are on by default. Add others, such as `Optimization` or `Analysis`, or all of them with `Full`. Older toolchains include everything.

### Added

- Store your own values as vertices with `InlineGraph`.
- Generate a complete graph with `CompleteGraph`, and cache the edges of any graph with `memoized()`.
- Rank vertices with `centrality`, using degree, closeness, betweenness, eigenvector or PageRank.
- Find the vertices and edges that hold a graph together with `articulationPoints`.
- Split a graph as cheaply as possible with `minimumCut` and the Stoer–Wagner algorithm.
- List every path between two vertices with `allPaths`, up to a `maxLength` if you like.
- Compute maximum flow with integer capacities.
- Compute the routes from one source to every vertex with `shortestPaths`, and handle negative weights with `.spfa`.
- Find a planar embedding with `planarEmbedding`, and coordinates to draw it with `planarDrawing`.
- Write and read graphs as DOT, GraphML and JSON.
- Use graphs, strategies and results across tasks. More types are `Sendable`.
- Read guides to [choosing a storage backend](https://github.com/tevelee/swift-graphs/blob/0.5.0/Sources/Graphs/Graphs.docc/Concepts/ChoosingStorageBackend.md) and [adding an algorithm](https://github.com/tevelee/swift-graphs/blob/0.5.0/Sources/Graphs/Graphs.docc/Concepts/AddingAnAlgorithm.md).

### Fixed

- `kShortestPaths` can be called from your code. It was not public before.
- Eulerian checks compare incoming and outgoing edges on directed graphs, and Hierholzer's algorithm handles parallel edges.
- DSatur counts each neighboring color once.
- The Watts–Strogatz generator removes an edge when it rewires it.
- Visitors that you pass to breadth-first, depth-first and uniform-cost searches, Bellman–Ford, bidirectional Dijkstra and Floyd–Warshall receive events.

### Performance

- Searches use concrete types for their queues, stacks and property maps instead of dynamic dispatch.

## [0.4.4](https://github.com/tevelee/swift-graphs/releases/tag/0.4.4) - 2025-10-26

### Added

- Turn a lazy graph into an adjacency list with `materialize(from:)`, for algorithms that need every vertex.
- Give edges of any graph a computed property. The graph no longer needs stored edge properties.
- Run shortest-path and spanning tree strategies with weights that are not stored in the graph.
- Find all shortest paths to the nearest vertex that meets a condition.

## [0.4.3](https://github.com/tevelee/swift-graphs/releases/tag/0.4.3) - 2025-10-22

### Fixed

- The package builds for WebAssembly and in Swift 5 language mode.

## [0.4.2](https://github.com/tevelee/swift-graphs/releases/tag/0.4.2) - 2025-10-21

### Added

- List every shortest path between two vertices with `allShortestPaths` and `.backtrackingDijkstra`.

### Fixed

- The package builds on Linux.

## [0.4.1](https://github.com/tevelee/swift-graphs/releases/tag/0.4.1) - 2025-10-21

### Changed

- The documentation describes the redesigned API more accurately. The API itself stays the same.

## [0.4.0](https://github.com/tevelee/swift-graphs/releases/tag/0.4.0) - 2025-10-20 — Redesign

The library was rewritten around small protocols, inspired by the [Boost Graph Library](https://www.boost.org/doc/libs/1_89_0/libs/graph/doc/table_of_contents.html). Code for 0.3.0 has to be rewritten too.

### Changed

- Protocols describe what a graph can do. `IncidenceGraph` lists outgoing edges, `BidirectionalGraph` adds incoming ones, and `VertexListGraph` and `EdgeListGraph` list everything. Each algorithm asks only for what it needs.
- Graphs use descriptors to identify vertices and edges. Property maps hold the data.
- `AdjacencyList` replaces `ConnectedGraph`, `DisjointGraph` and their hashed versions.
- Strategies take the edge weight as an argument, as in `.dijkstra(weight: .property(\.weight))`. The `Weighted` protocol is gone.

### Added

- Store dense graphs in an `AdjacencyMatrix`, bipartite ones in a `BipartiteAdjacencyList`, and sparse edges in coordinate (COO) or compressed (CSR) form.
- Define your own vertex and edge properties, stored or computed.
- Look at a graph as `reversed()`, `undirected()`, `complement()` or `filtered`, without copying it.
- Watch what an algorithm does with visitors.
- Read BFS, DFS, best-first, uniform-cost, depth-limited and iterative deepening searches as sequences.
- Find cliques with Bron–Kerbosch and communities with Louvain.
- Order vertices with smallest-last and Reverse Cuthill–McKee.
- Find connected components with a depth-first search or union-find, and sort topologically with Kahn's algorithm.
- Read documentation on graph concepts, architecture and each algorithm.

## [0.3.0](https://github.com/tevelee/swift-graphs/releases/tag/0.3.0) - 2024-12-17

### Added

- Find the shortest path to the nearest node that meets a condition with `shortestPath(from:until:using:)`.
- List every shortest path with `allShortestPaths`.
- Skip cycles but still visit a node on several paths with `acyclic()`. Keep the nodes seen so far with `trackVisitedNodes()`.
- Convert connected graphs with `makeDisjoint()`.

## [0.2.0](https://github.com/tevelee/swift-graphs/releases/tag/0.2.0) - 2024-10-08

### Changed

- The package needs Swift 5.9 or later.
- Random graph generators return nodes and edges, so you can create connected, disjoint and binary graphs from them.

### Added

- Find the best few routes with `kShortestPaths` and Yen's algorithm.
- Search from both ends with `.bidirectionalDijkstra()`.
- Traverse with `.bestFirstSearch` or `.iterativelyDeepeningDFS`, and stop at a depth with `limited(maxDepth:)`.
- Remember where each visit came from with `trackAncestor()`.

## [0.1.3](https://github.com/tevelee/swift-graphs/releases/tag/0.1.3) - 2024-10-03

### Changed

- The package declares its minimum platforms: iOS 13, macOS 10.15, Mac Catalyst 13, tvOS 13, watchOS 6 and visionOS 1.

## [0.1.2](https://github.com/tevelee/swift-graphs/releases/tag/0.1.2) - 2024-10-03

### Fixed

- The package builds with older versions of Swift 5.

## [0.1.1](https://github.com/tevelee/swift-graphs/releases/tag/0.1.1) - 2024-10-02

### Changed

- `ConnectedHashBinaryGraph` is now `ConnectedBinaryHashGraph`, and `DisjointHashBinaryGraph` is `DisjointBinaryHashGraph`.

### Added

- Read the documentation in DocC format.

## [0.1.0](https://github.com/tevelee/swift-graphs/releases/tag/0.1.0) - 2024-10-02

### Changed

- `GraphProtocol` is now `GraphComponent`, and `WholeGraphProtocol` is `Graph`. The concrete `Graph` type is `ConnectedGraph`.
- Edges without a value use `Empty` in place of `Void`, so they can be compared and hashed.

### Added

- Color nodes with DSatur and Welsh–Powell.
- Compare the structure of two graphs with `isIsomorphic`, using VF2 or Weisfeiler–Lehman.
- Generate random graphs with the Erdős–Rényi, Barabási–Albert and Watts–Strogatz models.
- Include nodes without edges with `DisjointGraph`.
- Add and remove nodes and edges with `MutableGraph`.
- Look up neighbors with `adjacentNodes(to:)` and `degree(of:)`.

## [0.0.2](https://github.com/tevelee/swift-graphs/releases/tag/0.0.2) - 2024-09-29

### Added

- Use the package with Swift 5.8 and later. It needed Swift 6 before.
- Find a path to any node that meets a condition with `shortestPath(from:to:satisfying:using:)`.
- Create graphs from any sequence of edges.

## [0.0.1](https://github.com/tevelee/swift-graphs/releases/tag/0.0.1) - 2024-09-29 — Initial release

### Added

- Describe directed graphs with `Graph`, `BinaryGraph`, `GridGraph` and `WeightedGraph`, or compute edges on demand with `LazyGraph`.
- Transform graphs: transposed, undirected, complement, residual and bipartite.
- Traverse breadth first or depth first, in preorder, inorder or postorder. Track the depth or path of each visit, or visit each node once.
- Find shortest paths with Dijkstra, A\* and Bellman–Ford, or between all pairs with Floyd–Warshall and Johnson.
- Find minimum spanning trees with Kruskal, Prim and Borůvka.
- Compute maximum flow and minimum cut with Ford–Fulkerson, Edmonds–Karp and Dinic.
- Find strongly connected components with Kosaraju and Tarjan.
- Find Eulerian and Hamiltonian paths and cycles.
- Match bipartite graphs with Hopcroft–Karp, and color nodes with a greedy algorithm.
- Check whether a graph is connected, cyclic, a tree, bipartite or planar, and sort it topologically.
