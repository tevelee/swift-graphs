# Changelog

Changes that affect people who use Swift Graphs, newest first. [Add an entry](CONTRIBUTING.md#changelog) when your change is one of them.

## Unreleased

### Added

- Pass a grid’s lazy vertex, edge or incidence sequence to another task without building an array. Copies of a partially consumed iterator resume independently.
- Use `.dial(maximumEdgeWeight:)` and `.zeroOneBFS()` with stored `BinaryInteger` edge values, including `UInt8`. Both strategies still return `Int` distances.
- Return `Vertex` rows from worker tasks and assemble an `InlineGraph` in the order you choose when the vertex values are `Sendable`.
- Share an undirected view’s edge listing or iterator when the corresponding base value is `Sendable`. Its incoming and outgoing rows also support transfer when the graph and vertex are `Sendable`.
- Use Bellman–Ford on a graph that lists vertices and computes outgoing edges, including `lazy.withVertices(tasks)`. A directed graph with an edge list still uses its existing order.
- Consume one accepted edge at a time with `graph.spanningTreeEdges(using: .boruvka())`. Each iterator weighs all edges on its first request and resumes the current merge round on the next.
- Use Kruskal and Borůvka on a graph that lists vertices and supplies outgoing edges. The tree and forest queries taking `weight:` also work without a separate edge list.

- Type `.cases().` in `observing` to see the selectors for the current event stream, such as `.observing(.cases().treeEdgeTraversed)` on BFS. Custom events can opt in with `HasEventCases`.
- Reuse the topological orders of two factors in Cartesian, tensor, strong and lexicographic products. State expansion preserves acyclicity. See [the distance query migration](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#choose-a-distance-pass-on-a-product).
- Use `.observing(.edgeNotRelaxed)` to receive edges that did not improve a distance in Dijkstra, uniform-cost search, A*, bidirectional Dijkstra, Bellman–Ford and SPFA. Custom event streams can conform to `EdgeNotRelaxedEvent`.
- Use `KeyedGraph(streets, vertexValue: name, weight: .property(Minutes.self))` to copy selected values into a graph you can share across tasks when its keys and values are `Sendable`.
- Read the radius, diameter, center and periphery from `table.eccentricities()` without repeating an all-pairs search.
- Use Prim to select a tree, forest or sequence of edges even when edge descriptors cannot be compared for equality.
- Find the closest matching destination or its cost on a saved `DistanceRow` with `closestVertex(where:)` and `shortestDistance(where:)`.
- Use `.observing(.vertexFinished)` to receive finished vertices from traversals, weighted searches, topological sorts and connectivity algorithms that emit this event. Custom event streams can conform to `VertexFinishedEvent`.
- Use `EventCases` on `DAGPaths`, `Dial`, `TimeDependentDijkstra` and `EdmondsBlossom` to observe individual events, including arrival times, contracted blossoms and matching sizes.
- Read `IndexedPropertyMap.values` in slot order or `GridGraph.VertexMap.values` in row-major order. Share the array across tasks when its elements are `Sendable`, even when the index function captures local state.
- Reuse an `IndexedPropertyMap` or `GridGraph.VertexMap` between searches with `fill(with:)`. For distance maps, pass `nil` to mark every vertex undiscovered.
- Find the fewest hops from several starting vertices to one destination with `unweightedDistance(fromAnyOf:to:)`. Pass an initially empty map with `storingIn:` to choose storage or keep the distances discovered along the way.

- Graph families can share lazy edge and neighbor sequences across tasks, including copies of their iterators. For `CompleteGraph`, the vertex type must be `Sendable`.
- Choose `.kosaraju()` for strong components or condensation on a graph that lists vertices and outgoing edges. The first pass builds any missing incoming rows.
- Check `graph.isCyclic(using: .unionFind())` on a graph that lists vertices and outgoing edges, including a lazy graph with `withVertices(_:)`.
- Use `.observing(.componentFinished)` to receive each group of vertices from weak or strong component searches and their lazy sequences.
- Ask for the minimum cost from several starting points with `shortestDistance(fromAnyOf:to:weight:)`. A single Dijkstra search stops when the destination settles.
- Group starting vertices by distance to a nearest destination with `starts.grouped(by: field)`. A `FlowField` now works as a read-only property map and shares its reverse search across queries.
- Get the complete route to a nearest destination with `FlowField.path(from:)`. It reuses the reverse search behind `nextStep(from:)` and keeps the original edge descriptors.
- Clear a saved `dictionary.propertyMap` between searches with `removeAll(keepingCapacity:)`, just as you can with `DictionaryPropertyMap`.
- Use `KeyedGraph(copying: view)` to edit a selection while keeping the stored values of its vertices and edges.
- Find the shortest route from any start to any matching destination with `shortestPath(fromAnyOf:until:)`. Add `weight:` to minimize cost or use `shortestDistance(fromAnyOf:until:weight:)` for the cost alone. Both queries accept `using:` to select a strategy.
- Call `isPlanar()` on a graph that lists edges and supplies their endpoints, even when it cannot list all vertices. Both `.leftRight()` and `.eulerFormula()` support this input.
- Use `ObservedAlgorithm.Wrapped` to name the underlying strategy or sequence and its associated types, such as `Wrapped.Graph` and `Wrapped.Weight`.
- Pass a product graph’s lazy edge sequence to another task when both factors and their vertex descriptors are `Sendable`. Each task can make its own iterator.
- Share a product graph’s vertex sequence and iterator across tasks when both vertex descriptor types are `Sendable`. The two graphs can stay local.
- Share a validated `BipartiteGraphView` across tasks when its base graph and vertex descriptors are `Sendable`.
- Forward built-in algorithm events and their payloads, including PageRank and eigenvector centrality iteration snapshots, to another task when the values they carry are `Sendable`.
- Use `.observing(.colorAssigned)` with breadth-first and depth-first bipartition checks.
- Build an `IndexedRootedTree(root:edges:in:)` from the parent edges chosen by a custom search, even on a graph without a vertex list.
- Pass indexed trees, forests and minimum spanning results to `AdjacencyGraph` clients. Neighbor queries follow the result’s outgoing edges.
- Pass a diagram’s `GraphClusterProjection` to an `AdjacencyGraph` client to read the visible neighbors of a group summary or expanded member.
- Use custom diagram layouts with clustered vertices when the original vertices and group keys are `Sendable`. A projection can cross tasks when its base graph is also `Sendable`, and an edit history can cross tasks when its state is `Sendable`.
- Read stored values, properties and projected costs on the visible edges of a `GraphClusterProjection`. Routes through a collapsed group skip travel within the group.
- Find the first visible edge between diagram vertices with `edge(from:to:)`. Clustered diagrams of bidirectional graphs also support `incomingEdges(of:)` and `reversed()` without building another index.
- Indexed trees, spanning trees and their forests keep a bipartite graph’s declared partitions within the result. On these results, `maximumMatching()` defaults to Hopcroft–Karp. Use `maximumMatching(using: .blossom())` for the general matching result.
- Mirroring a bipartite binary forest preserves its declared partitions. On these views, `maximumMatching()` now defaults to Hopcroft–Karp. Use `maximumMatching(using: .blossom())` for the general matching result.
- Append a random model to an existing mutable graph or view without providing an empty initializer. Preferential attachment still needs bidirectional incidence.
- Name the vertex and edge descriptors in `RandomGraphConstructible<Vertex, Edge>` when a graph factory also returns vertices or edges.
- Use `some EdgeValuedGraph<Vertex, Edge>` or `any EdgeValuedGraph<Vertex, Edge>` to specify both descriptor types while leaving the stored value type open.
- Share a `MinimumCostFlowResult` across tasks when the edge descriptors and flow values are `Sendable`. The result stores no vertices.
- Send a settled visit from Dial or 0–1 BFS, or a proposed `PathExtension`, to another task when its vertex and edge descriptors are `Sendable`.
- Pass filtered, induced, edge-selected, ordered, reversed, undirected and mirrored views to `AdjacencyGraph` clients even when the base graph only supplies incidences.
- Find all parallel edges with `edges(from:to:)` on any incidence graph with equatable vertex descriptors. Matches follow outgoing edge order.
- Use `addEdges(providing:edges:)` on graphs with writable vertex properties and mutable edges. Only batches that configure edges need writable edge properties.
- `WeightedGraph` uses the declared key and weight types for array literals with optional values. You can also save its initializers as functions taking arrays of labeled triples.
- `InlineGraph(vertices:edges:)` infers optional endpoints in pair literals and accepts typed initializer references with labeled pair arrays.
- `InlineGraph.addEdge(_:)` accepts any `EdgeProtocol` value, including edges with closure payloads. Removing or finding an edge by value still requires equality.
- Choose a partition and set vertex properties in one call with `addVertex(to:configure:)` on mutable bipartite graphs with writable vertex properties.
- Set binary child positions and add or move vertices between bipartite partitions through computed vertex and edge property views.
- Group vertices by saved eccentricity with `stops.grouped(by: reach)`. The `Eccentricities` property map keeps infinite costs separate from missing values.
- Use `stops.compactMap(row)` to collect recorded distances in order, skipping missing entries. This works with any property map whose values are optional.
- Read a saved `DistanceRow` as a property map with `row[destination]`, `stops.map(row)` or `stops.grouped(by: row)`.
- Read the starting vertex of a saved search with `BoundPaths.source` without reconstructing a route.
- Count tied routes with `saved.pathCount(to:in:)` after `recordingAllPredecessors()`. The count uses the saved costs without another search or building any paths.
- Read `distanceMap` and `predecessorMap` after `recordingAllPredecessors()`. The predecessor map keeps every optimal incoming edge in discovery order.
- Share a saved distance or predecessor map across tasks when its vertex and label are `Sendable`. The map keeps just that table and the lookup cancellation policy.
- Pass `vertexOrder:` when creating a complete `SingleSourceShortestPaths` or `AllPairsShortestPaths` result to build predecessor trees and graphs from a single-pass vertex list.
- Read `distanceMap` and `predecessorMap` directly from `BoundPaths` without keeping a separate copy of the saved search.
- Find the closest matching vertex or its cost on `BoundPaths` with `closestVertex(where:)` and `shortestDistance(where:)`.
- Filter destinations with `hasPath(to:)` on saved single-source paths, bound paths and results that record all optimal predecessors. Each check reads one distance.
- Ask for one route to a closest matching vertex with `shortestPath(where:in:)` after recording all optimal predecessors. It reconstructs only the selected route.
- Use `closestVertex(where:)` and `shortestDistance(where:)` on saved results that keep all optimal predecessors, without enumerating routes.
- Read `center` and `periphery` from saved eccentricities to find every vertex attaining the radius or diameter.
- Use `VertexPartition` as a read-only property map. `partition[vertex]` returns the group index or `nil` for an unassigned vertex.
- Query one component’s size with `DisjointSets.componentSize(containing:)` without collecting all groups.
- Save the current groups of an incremental network with `DisjointSets.partition()`, including isolated vertices in insertion order.
- Collapse a graph with `components.condensation(in:)` or its reducing overload without enabling Connectivity when you already have the strong components.
- Create component and community results from a saved `VertexPartition` in constant time, preserving group order and the membership index.
- Use minimum cuts, articulation point results and topological generations as dictionary keys when their values are `Hashable`. Cut keys count repeated edges and ignore edge order.
- Compare `VertexPartition` values across component and community results or use them as dictionary keys. Group indices and empty groups matter. Member order within each group does not.
- Run `communities()` and weighted Louvain on graphs that list vertices and outgoing edges, including single-pass inputs.
- Choose a vertex order directly on graphs that list vertices and outgoing edges. Greedy coloring and Louvain community detection share a single pass over those edges with built-in orderings.
- Compute `.eigenvector()` centrality on graphs that list vertices and outgoing edges. The first iteration reads each outgoing row once when incoming edges are unavailable.
- Custom `PageRankAlgorithm` strategies can implement just the score writer. The default `centrality(in:observation:)` collects the ranking without rereading the graph.
- Use `CentralityResult` as a read-only property map of raw scores, including as the restart weights for personalized PageRank.
- Check `complement.edges().contains(edge)` with at most one base edge lookup. Complement rows and lookups reuse indexed vertex membership through filters and cancellation views.
- Traverse incoming edges of a complement with `predecessors(of:)` or `reversed()` without building an incoming edge index.
- Use complements, graph products and state-expanded views with `AdjacencyGraph` clients. Neighbor queries keep outgoing order and parallel steps.
- Observe proposed steps in depth-first simple path searches with `.observing` on the strategy or its lazy result.
- Group destinations by saved distance with `Dictionary(grouping:by:)`. `Cost` is now `Hashable` when its weight is `Hashable`.
- Read the selected edge with `FlowField.nextEdge(from:)` to distinguish parallel services that share a next stop.
- Built-in graph families check edge membership from the endpoints without enumerating edges.
- Check `contains(edge:)` on graphs that list equatable edge descriptors. Either direction matches a symmetric undirected edge.
- Group vertices by their assigned color with `vertices.grouped(by: coloring)`. A saved `GraphColoring` is a read-only property map.
- Read maximum and minimum-cost flow results as property maps. Use `edges.grouped(by: flow)` to group edge descriptors by the amount they carry.
- On a `GridGraph`, both `grid.contains(edge:)` and `grid.edges().contains(edge)` take constant time.
- Checking an edge in `GridGraph.cells` tests at most its two endpoints. A vertex filter on an undirected grid also skips unrelated cells.
- An undirected grid checks either direction of an edge in constant time. Its edge listing recognizes only the stored direction.
- Use `graph[key, default: 0] += 1` to update a vertex value in a `KeyedGraph`, adding the vertex on its first edit.
- Use `order.acyclicView(in: graph)` to check a saved topological order against a graph and reuse it without sorting again.
- Use `LadderGraph`, `HypercubeGraph` and `CompleteBipartiteGraph` directly as `TopologicallyOrderedGraph`. With Connectivity and Pathfinding enabled, `shortestDistances(from:weight:)` on these graphs now gives the existing deprecation warning for ordered graphs. Use `shortestDistances(from: start, using: .dijkstra(weight: cost))` to keep the same results or `checkedShortestDistances(from:weight:)` for a checked row.
- Write a maximum matching to a partner map with `maximumMatching(storingPartnersIn:)` on general graphs. It uses Edmonds’ blossom algorithm. Bipartite graphs keep Hopcroft–Karp as their default.
- Read stored and computed vertex properties through `complement()`, including with `vertexMap(of:)`.
- Use `VertexValuedGraph` and `storedValue(of:)` to read vertex values through views of a `KeyedGraph`. Custom graphs that adopt the protocol also supply vertex values to the built-in serialization formats.
- Create a reusable Lifelong Planning A* strategy with `LPAStar(weight:heuristic:)`. The heuristic is optional, as it is for `DStarLite`.
- Check one vertex with `isMatched(_:)` or `isUnmatched(_:)` on a general matching without building the set of matched vertices.
- Pass a bipartite `MatchingResult` to `BipartiteGraph` clients without reassigning isolated vertices. On the result, `maximumMatching()` now defaults to Hopcroft–Karp. Use `maximumMatching(using: .blossom())` for a general matching.
- Pass either matching result to `AdjacencyGraph` clients to read the selected partner from either endpoint.
- Read a saved bipartite or general matching as a partner map. `workers.map(matching)` lists shifts in roster order, with `nil` for unassigned workers.
- Use `.betweenness(isDirected: false).unnormalized()` to count unordered pairs when each undirected edge is stored in both directions.
- Use the same `AdjacencyGraph` client on a grid and its incidence snapshot. Both list neighbors in outgoing edge order.
- Pass lazy incidence graphs, their `withVertices(_:)` views and lazy trees to `AdjacencyGraph` clients. Reading a prefix consumes only the requested neighbors.

### Performance

- When a partition covers only part of a graph, `quotient(by:)` and its reducing overload stop reading the vertex list after the last assigned source.
- `isSink(vertex:)` stops at the first neighbor on lazy incidence graphs. Filtered source and sink checks stop at the first visible edge.
- Sparse selections with `induced(by:)` and complement endpoint lookups keep indexed membership through filters and cancellation views backed by a set, dictionary keys or a closed integer range.
- Verifying a bipartition, topological order or cycle on an unindexed ordered or COO adjacency list scans stored endpoints at most once.
- Verifying a directed or odd cycle stops reading each outgoing row once it establishes the required steps. An odd cycle can skip a row when both adjacent steps are already known.
- `MaximumFlowResult.isCutEdge(_:)` now takes expected constant time. Reading `minimumCut` reuses the same index and preserves every crossing edge.
- Verifying a matching on a bipartite list with ordered or COO edge storage scans the edge list once, even when many vertices have no outgoing edges.
- Copying a saved matching into a partner map now uses the stored pairs directly, avoiding a dictionary lookup for each matched vertex.
- On Swift 6.2 and later, editing a stored vertex property through a computed edge property view can reuse the base graph’s storage. The same applies to stored edge properties in a computed vertex property view.

### Changed

- On Swift 6.2 and later, property bags and the default adjacency lists and matrix no longer conform to `Sendable`. Generic properties can hold mutable references. Share a topology snapshot or a selected value with `P.Value: Sendable`. See the [migration guide](Sources/Graphs/Graphs.docc/Migration.md#share-selected-values-from-an-adjacency-graph).
- `MultiSourceSearchAlgorithm` now requires only `search(fromAnyOf:in:observation:)`. Generic helpers and custom strategies that also support single-source queries should declare `SearchAlgorithm` or `ShortestDistancesAlgorithm` as needed.
- When a lazy graph needs a vertex list for a whole-graph check, the compiler now suggests both `withVertices(_:)` for the full graph and `induced(by:)` for a finite selection.
- When `.value` cannot supply an edge cost, the compiler now suggests converting a stored value, reading the edge descriptor or using a named property.
- Choose an assignment objective with `.hungarian(minimizing: cost)` or `.hungarian(maximizing: score)`. The two-step `.hungarian()` shorthand has been removed.
- Wrap an edge cost with `.nonnegative`, as in `.nonnegative(.value(\.minutes))`. This replaces `.nonnegativeEdge`, `.nonnegativeValue` and both `.nonnegativeProperty` overloads. See [the migration examples](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#wrap-a-signed-cost-reader).
- Run `swift run CustomAlgorithm` to try one custom strategy with a fixed destination or a goal predicate. The example skips routes whose cost exceeds the integer range.
- The Hungarian assignment example now shows how to read costs directly with `.value` and compare totals larger than the stored integer type.
- Check whether a nearest-source search finished by reading the Boolean from `shortestDistances(fromAnyOf:storingIn:using:)` with an `inout` map. Existing calls can ignore it. Saved function references returning `Void` keep working.
- Choose graph products with `left.products(with: right)` followed by `cartesian()`, `tensor()`, `strong()` or `lexicographic()`. These replace the four individual product methods. The concrete graph initializers remain available.
- In generic helpers requiring both `EdgePropertyGraph` and `EdgeValuedGraph`, `let properties = graph[edge]` now prefers named properties. Use `graph.costs(.value)[edge]` for the [stored value](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#read-a-stored-edge-value-alongside-named-properties).
- Share `base.overriding(changes)` across tasks when the base property map and the dictionary are `Sendable`. Rebuild clients for the new `OverriddenPropertyMap` return type.
- When bidirectional search needs incoming edges, the compiler now suggests a forward search or an incoming edge index.
- Use `makeVertexMap()` and `makeEdgeMap()` to store several typed properties per vertex or edge. These replace `makeVertexPropertyMap()` and `makeEdgePropertyMap()`. For code that also supports 0.13, [pass the property containers explicitly](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#create-sparse-maps-for-several-properties).
- `CentralityResult.mostCentralVertex()` stops reading scores at the first vertex with the maximum raw score and uses constant extra space.
- Use `graph.eulerian.hasPath()` and `graph.eulerian.hasCycle()` for eligibility checks. With Advanced enabled, use `graph.eulerian.path()` and `graph.eulerian.cycle()` to construct trails. Each method still accepts the same strategies.
- Use `graph.hamiltonian` for path and cycle searches, existence checks and the Dirac and Ore conditions. With Advanced enabled, `graph.hamiltonian.path(from: start, to: end)` now works without an explicit strategy. See the [migration guide](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#group-hamiltonian-queries).

### Fixed

- A sequence or iterator interrupted during creation on a cancellation-aware view stays empty in another task. Memoized state expansions preserve a single-pass input for retry, including an edge that interrupted its own read. You can share either one when its underlying sequence or iterator is `Sendable`.
- The compiler now explains how to check a signed cost while keeping its original reader. It no longer suggests Bellman–Ford for queries such as `search(fromAnyOf:using:)` that cannot use it. See [Choosing a search for signed costs](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md#choose-a-search-for-signed-costs).
- Cancelling the creation of an undirected row iterator now stops both halves, even if a different task later calls `next()`.
- A graph product now discards an interrupted factor vertex list. Vertex and edge iterators created in a cancelled task stay empty when another task reads them.
- A graph product stops both factors when cancellation interrupts the creation of an incoming or outgoing row or its iterator. A later reader cannot resume the interrupted row in a different task.
- A lexicographic product built in a cancelled task now reports zero edges and empty incidence rows when its captured right vertex list is empty.
- Kosaraju’s algorithm now finds the same strongly connected components on single-pass undirected views as on repeatable inputs. This also fixes the default bidirectional query and `condensation(using: .kosaraju())`.
- When a spanning forest query uses Prim with a start vertex, the compiler now explains how to select one component or span the entire graph.
- Inside `withTaskCancellation`, reading an endpoint through `.undirected()` stops when a vertex filter cancels the task, even if the view is memoized.
- Calling `withTaskCancellation` on an existing cache now stops between pulls of a directly supplied row. The original graph can resume the same input without opting into cancellation.
- A memoized cancellation-aware graph can resume a directly supplied single-pass sequence of incoming edges, outgoing edges or neighbors after an interrupted read. The input stays available until its vertex is evicted or the cache is invalidated.
- A memoized cost projected with `costFromBase(_:)` now retries temporary misses from a settled search. A fallback read inside a search observer no longer replaces the final distance.
- Dial and 0–1 BFS leave the supplied distance map untouched when a single-source search starts inside an already cancelled `withTaskCancellation` scope.
- `unweightedDistance(from:to:storingIn:)` records zero in a shared distance map when the source is the destination, even when passed without `&`.
- On a cancellation-aware graph, `shortestPathCount` and `pathCount` return `nil` even when the final lookup cancels the task. Zero still means the destination is unreachable.

- For vertices that are `Equatable` without being `Hashable`, `edges(from:to:)` now skips hidden endpoints through reversal, computed properties and task cancellation. This leaves single-pass rows available for the next lookup.
- Endpoint queries on a memoized filter inside `withTaskCancellation` return nil when a predicate cancels the task and skip the remaining predicates.
- When a single-pass edge iterator cancels while producing an edge, retrying a memoized filter or sort now includes that edge and the rest of the row.
- On an ordered graph, `edge(from:to:)` inside `withTaskCancellation` stops collecting, comparing and checking destinations on cancellation. A memoized lookup can retry a single-pass row.
- Wrapping an existing filtered graph in `withTaskCancellation` now stops `edge(from:to:)` before it reads the next candidate. A memoized view can resume the same row on retry.
- Dial and 0–1 BFS stop before reporting an improved edge when saving the predecessor or its origin cancels the search on a cancellation-aware graph.
- Timetable searches stop before comparing an arrival returned by a cancelling service or reporting a stop whose time comparison cancelled the search.
- Wrapping an existing filter in `withTaskCancellation` skips the vertex predicate if resolving the stored endpoint key cancels the task.
- On an undirected graph without a vertex or edge list, `filtered()` and `filtered(includeVertex:)` now preserve both directions when you select a link with `retainingEdges(_:)` or `induced(byEdges:)`.
- Ordering the outgoing edges of a filtered or induced graph now leaves single-pass rows untouched when `edge(from:to:)` or `edges(from:to:)` asks for a hidden vertex.
- Wrapping an existing `orderingOutgoingEdges(by:)` view in `withTaskCancellation` stops collecting and sorting outgoing edges when the task is cancelled.
- Wrapping an existing `induced(by:)`, `induced(byEdges:)` or `retainingEdges(_:)` view in `withTaskCancellation` stops scanning hidden edges when a read cancels the task.
- Wrapping a memoized filter or sort in `withTaskCancellation` stops row and neighbor reads on cancellation. Retry a retained row without reopening its single-pass input.
- A filter on sorted edges now stops the underlying sort when cancelled inside `withTaskCancellation`. Reversal, computed properties, incoming indexes, acyclic views and bipartite views preserve cancellation during row reads.
- Wrapping a filtered graph in `withTaskCancellation` interrupts vertex and edge scans, counts and degrees even when the remaining candidates are all hidden.
- Bellman–Ford and SPFA now stop before the next observer callback when a vertex lookup or cost calculation cancels a search on a cancellation-aware graph.

- On a cancellation-aware graph, `shortestDistances(from:storingIn:using:)` and `recordDepths(in:)` now keep earlier BFS depths without writing a depth whose lookup was interrupted.

- When reading a vertex value or computing an edge weight cancels a task on a cancellation-aware view, `KeyedGraph` and `WeightedGraph` copies now stop before inserting that vertex or edge.
- `tree()` and `makePredecessorGraph()` on a bound single-source result now preserve vertex order even when the search consumed a single-pass vertex list. This includes rows extracted from an all-pairs table.

- Edge costs bound with `graph.costs(.map(...))` or `graph.costs(.nonnegative(.map(...)))` now preserve the map’s memoization behavior inside a search observer.

- Inorder DFS now reuses single-pass left and right child positions across roots and when a shallower path reopens a vertex.
- `reachableVertices(fromAnyOf:using:)` now reuses single-pass outgoing edges across built-in traversals. A later source can reach a vertex beyond the first source’s depth or cost limit.
- On an induced subgraph with sorted outgoing edges, you can repeat `longestPathSubgraph` or `transitiveReduction()` without losing the original edge order, even when each row can only be read once.

- On a reversed induced subgraph, saved predecessor paths, critical paths and transitive reductions now keep incoming edges available even when listing edges consumes a single-pass row.

- A rejected custom embedding no longer triggers `.nonPlanarFound` in a drawing observer. The drawing still returns `nil` for a malformed rotation or one that belongs to a different graph.

- A BFS distance query with a budget or a traversal policy now skips the goal’s successors just like a path query. Observing the search still includes the full visit.

- A single search for a path or distance from the nearest source skips the destination’s outgoing edges. This avoids unnecessary work on lazy graphs. Observers still receive the complete visit.

- On cancellation-aware graphs, BFS, iterative deepening DFS, Dijkstra, uniform-cost search and A* skip the remaining traversal rules when a rule cancels the task.
- A lookup inside a search observer no longer caches a temporary miss in `routes.memoized()`, `routes.paths().memoized()` or their property-map transforms, including the base values of computed vertex and edge property maps. Later requests can still settle the destination.
- Save `.bellmanFord()`, `.spfa()` or `.yen()` as a strategy without spelling out `weight: .value`. Swift can resolve the same calls in generic helpers that use more than one operation.
- A synchronous observer can query earlier results from the same `SettledPaths` without restarting the search or trapping. A vertex that has yet to settle returns `nil` inside the observer.
- In `withPropertyMap`, an in-place edit such as `counts[key] += 1` reads the record once and updates that same record. A dictionary creates a missing record only once.
- Code completion now suggests `storedValue(of:)` on graph views that preserve stored vertex values, including filtered and reversed graphs.
- Swift 5.9 and 5.10 can build graph views that forward stored vertex values, including bipartite, acyclic and computed property views.
- `graphClusters(by:padding:_:)` accepts a `VertexPartition` without a type annotation on the content closure. Unassigned vertices stay outside the clusters.
- Store a `.dag()` strategy once and reuse it for shortest and longest paths. Swift can also resolve `.dag()` in generic helpers that ask for both paths or combine a path with a distance map on an ordered graph.
- Enabling `Routing` no longer makes `Distance` ambiguous on observed breadth-first search and Dijkstra strategies. For an observed strategy, use `Distance` for a row of distances, `GoalDistance` for a goal query such as A*, and `SolutionDistance` for anytime solutions. Generic algorithms still use `A.Distance`.
- On cancellation-aware binary graphs, `leftNeighbor(of:)` and `rightNeighbor(of:)` discard interrupted lookups. A subtree fold skips the interrupted child’s value.
- Pass `tree.isLeaf` directly to `filter` on a rooted tree or forest with incoming edges. Both `tree.isLeaf(v)` and `tree.isLeaf(vertex: v)` still work.
- On cancellation-aware forests, `parent(of:)` discards an interrupted source lookup and `ancestors(of:)` keeps only completed steps.
- With task cancellation enabled, tree and forest indexes stop reading endpoints after interruption. A cancelled binary child lookup discards both positions.
- Within `withTaskCancellation`, `vertices(satisfying:)` and `edges(satisfying:)` skip a match interrupted during a property read or predicate.
- Bellman–Ford reads each undirected incidence once per search even when the vertex list repeats a descriptor.
- Contraction hierarchies rank each vertex once and preserve shortest paths when the vertex listing repeats.
- Stoer–Wagner discards an interrupted minimum cut when hashing a vertex or edge cancels the task during result construction.
- Multi-source BFS with a traversal rule that checks the origin can now find routes through a shared junction even when its outgoing edges can only be read once.
- Code completion shows flow, cut and spanning tree edge queries only when the graph meets their strategy requirements. Existing calls keep the same spelling.
- The default maximum-flow property map adapter copies saved totals, including reverse flow on undirected edges, without reading a single-pass edge list twice.
- `MaximumFlowResult.saturatedEdges(in:)` includes reverse directions on undirected graphs for custom strategies, including repeated parallel edges.
- A cancelled edge lookup in `MaximumFlowResult.residualGraph(in:)` stops before reading more endpoints or flow values.
- With task cancellation enabled, the default partner and edge flow map adapters skip the strategy when the task is already cancelled.
- Stoer–Wagner reads each distinct vertex once when building a minimum cut, so repeated listings no longer inflate link weights.
- Code that catches errors inside `withTaskCancellation` now gets `CancellationError` when a partition lookup is interrupted or a cycle check starts after cancellation.
- Matching and maximum-flow verification throw `CancellationError` when a lookup is interrupted inside `withTaskCancellation`, even when the caller catches errors within the closure.
- Inside `withTaskCancellation`, topological generation queries stop grouping jobs when a row read or vertex comparison interrupts the task. They discard the unfinished batches.
- Maximum-flow results keep the two sides of the minimum cut disjoint when a graph lists the same vertex more than once.
- With task cancellation enabled, interrupted `BoundPaths` distance lookups return nil and saved goal queries stop before comparing costs if the predicate cancels the task.
- With task cancellation enabled, eccentricity, radius and diameter queries stop if a distance comparison cancels the task.
- With task cancellation enabled, closeness and harmonic centrality stop reading a saved distance row as soon as a lookup is interrupted.
- Quotients and strong component condensations count each crossing edge once when the vertex list repeats a source. Parallel edges keep their multiplicity.
- With task cancellation enabled, `snapshot()` and `snapshot(reachableFrom:)` stop before the next index write when resolving a destination or indexing a descriptor cancels the task.
- Betweenness and eigenvector centrality discard interrupted score writes. PageRank and eigenvector centrality stop building iteration snapshots as soon as a vertex hash cancels the task.
- When hashing a vertex cancels a score write, degree centrality stops before its next event and closeness centrality discards the interrupted ranking.
- Cancelling a vertex lookup or endpoint read stops incidence indexing in bipartition, weak component, articulation point and Prim searches.
- Inside `withTaskCancellation`, `induced(by:)` stops intersecting vertices when a listing or membership check cancels the task. Interrupted endpoint queries return `nil` without reading the next endpoint.
- Complement lookups and outgoing rows stop before another comparison or hash when a vertex membership check cancels the task.
- When filtering a graph complement, row and edge lookups use the same stored vertex keys as membership checks, even if a query uses a different but equal spelling.
- Inside `withTaskCancellation`, weak neighbor indexing stops between the two directions of an edge. Observed coloring also skips the destination if recording the edge cancels the task.
- With task cancellation enabled, greedy coloring and DSatur stop searching a custom palette when constructing or comparing a color cancels the task. They keep completed assignments and skip the interrupted one.
- After `retainingEdges(_:)` on an induced subgraph, memoized queries and saved predecessor subgraphs now list the same edges they traverse, even when each outgoing row can only be read once.
- Selecting edges by identity with `retainingEdges(_:)` ignores invalid descriptors, even when two matchings use the same pair index for different edges.
- Iterating `GridGraph.edges()` skips rows with no possible moves, even when the entire grid has no edges.
- Large cycle, wheel, ladder and complete bipartite graphs avoid integer overflow when reading neighbors. A ladder can report exactly `Int.max` edges.
- With task cancellation enabled, counting or listing filtered undirected edges stops calling predicates as soon as a check cancels the task, even on a saved spanning forest.
- Filtered vertex membership applies the predicate to the listed vertex, even when an equal query uses a different Unicode representation.
- Vertex filters on keyed graphs, inline graphs and their products use the stored vertex key for edge and neighbor queries, even if a caller or an edge uses an equal spelling.
- Vertex filters on snapshots, indexed trees and forests, minimum spanning results and matchings use the keys listed by the result, even when a query uses an equal spelling.
- GraphML imports into `KeyedGraph` now read an unclaimed `<data key="value">` before applying a default when the declared key has no data. Explicit data under the declared key still wins.
- JSON, DOT and GraphML imports skip property storage for vertices and edges without matching values and write all matching fields together.
- JSON and DOT imports read each selected property once per vertex or edge. If you request only edge properties, JSON skips vertex properties and vice versa, even with a shared list.
- Strict DOT exports throw if two edges would merge. Use `.dot()` to preserve parallel edges, or `.dot(directed: false)` to keep both directions as separate undirected edges.
- DOT exports reject a default or per-item `value` attribute where the graph stores vertex or edge values. Use `label` to display a weight.
- Like `sorted(by:)`, `min(by:)` and `max(by:)` read a property map once per element in input order, even for a single element.
- Invalidating a memoized property now keeps a replacement value loaded while comparing a key during an active read.
- Cancelling a nearest-source search while its iterator adds roots leaves that iterator empty. A new iterator retries with every saved root.
- Dijkstra stops before reporting an edge or writing a new tentative distance when comparing costs cancels the search. Settled distances remain available. Widest and minimax path searches also stop before checking the next queued distance.
- Searches with a zero discovery or expansion limit skip source setup, including A* heuristic and priority callbacks.
- When `Generation` is disabled, `.independentEdges` now tells you which trait to enable.
- When `Pathfinding` is disabled, `.bestFirst(heuristic:)` now tells you which trait to enable, including calls with an observer.
- When a trait is disabled, `labelWeaklyConnectedComponents(storingIn:)` now points to `Connectivity` and `contractionHierarchy(weight:vertexRank:)` points to `Pathfinding`.
- When a trait is disabled, depth-first path enumeration and shortest paths to a predicate now point to `Pathfinding`. Flow queries that write an edge map and Hungarian matching with an observer point to `Optimization`.
- When a trait is disabled, weighted traversals now point to `Pathfinding` and `coloring(storingIn:)` points to `Analysis`.
- When `Routing` is disabled, D* Lite and Lifelong Planning A* calls now identify the required trait even when you observe or update the planner.
- When `Routing` is disabled, queries on landmark indexes, anytime solutions and Pareto routes now point to the missing trait.
- GraphML imports on Linux preserve a leading U+FEFF in CDATA sections, including property defaults.
- Louvain assigns each vertex to one community and counts its outgoing links once, even when the vertex listing repeats.
- Planarity checks and drawings count each distinct vertex once when computing the Euler edge bound and grid dimensions.
- Dirac and Ore checks and Hamiltonian searches count each vertex once, even when it appears several times in the vertex list.
- `CentralityResult` returns `.incomplete` for a NaN score so that an unordered value cannot win the ranking. Infinite scores still participate.
- Normalized centrality scores stay in `0...1` when a reciprocal distance overflows. Raw scores and ranking are unchanged.
- Depth-first simple path searches stop before further vertex checks when a row read or destination comparison cancels the task.
- Searches that reuse outgoing edges skip the cache write when opening a row cancels the task.
- Saving all shortest-path predecessors stops at an interrupted distance or row lookup before hashing another key.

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
