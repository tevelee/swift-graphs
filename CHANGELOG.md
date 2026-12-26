# Changelog

Changes that affect people who use Swift Graphs, newest first. [Add an entry](CONTRIBUTING.md#changelog) when your change is one of them.

## Unreleased

The [migration guide](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md) shows how to update code that the changes below affect.

### Changed

- Filtered views use standard array iterators to replay retained vertices and projected edges. A cancelled iterator stays exhausted, and a new iterator can still read the retained values.
- Swift 6.3 and newer emit small search, traversal and route forwarding methods in the client. Their call sites and results stay the same.
- Custom edge stores now implement `addEdgeWithChanges(from:to:)` and inherit `addEdge(from:to:)`. Inserting an edge no longer defaults to scanning the entire store.
- Write `.infinite` for an infinite `Cost`. In a distance lookup, `nil` means the entry is missing.
- A custom `ShortestDistancesAlgorithm` implements the in-place operation and reports whether it finished. Map-returning queries use that operation automatically.
- `LazyIncidenceGraph` accepts sequences of neighbors and edges, including `graph.successors` and filtered rows. Generic functions that index rows or call `materialize(from:using:)` may need to spell out `Edges: Collection`.
- Use `NoValue` for absent keyed values and `addVertex(_:)` for isolated keys. Keyed graphs conform to `Equatable` and support coding when their keys and values do.
- Queue entries, the DFS stack frame and contraction hierarchy shortcuts are now internal. Public visits, events and encoded shortcuts are unchanged.
- `induced(by:)` checks the requested vertices directly on indexed listings, including filtered grids.
- `adjacentVertices(of:)` lists the destinations of outgoing edges on every graph. Adjacency lists, adjacency matrices and keyed graphs used to include the sources of incoming edges. Use `weakNeighbors(of:)` for both directions.
- Graphs return `UniqueElements` or an array in place of `OrderedSet`. The order, `contains(_:)` and `firstIndex(of:)` stay the same. Wrap a result in `OrderedSet` or `Set` for set algebra.
- `contains(vertex:)` on a graph product checks the two factor listings in linear time instead of scanning every pair.
- Graph products, `complement()` and `expanded(initialState:transition:)` moved from the core to the DerivedGraphs trait, which is on by default. If your dependency lists its traits without `.defaults`, add `"DerivedGraphs"`.
- `VF2`, which used to be `VF2Isomorphism`, no longer declares `edgeExamined`, which it never sent. Observe `mappingTried` for each pair of vertices that it compares.
- Greedy, DSATUR and sequential vertex coloring no longer declare `vertexSkipped`, which they never sent. Welsh–Powell coloring still sends it.
- On the first visit of a search, `predecessorEdge()` and `predecessor(in:)` return `nil`. They used to stop the program, and now return an optional on every visit.
- `path(in:)` and `path(to:in:)` on a visit return a `GraphPath`, like every other route, or `nil` if there is none. They used to return an array that left out the source.
- Read a weighted visit’s snapshot with `recordedPath(to:in:)`. The recorded route may improve on later visits.
- Events can gain cases in any release. End a `switch` over an event with `default` or `@unknown default`.
- Strategies are named after their factories. `.bfs()` makes a `BreadthFirstSearch` and `.dijkstra()` a `Dijkstra`. The sequence that a search returns adds `Visits`, so `Dijkstra` is now `DijkstraVisits` where you iterate over one. The migration guide lists every name.
- Each algorithm has one public type. `BellmanFordShortestPath` is now `BellmanFord`, for example. Instead of running `Kosaraju(on: graph)`, query the graph with `graph.stronglyConnectedComponents(using: .kosaraju())`.
- Only the library creates the sequences that a graph returns, their iterators and the values inside events. Call `graph.edges()` instead of creating `CycleGraph.Edges`, for example.
- `distanceRows(using:)` returns a `DistanceRow` for each source. Check `isComplete` before using a row for analysis.
- A type whose name ends in `Algorithm` is always a protocol. `GreedyColoringAlgorithm` is now `GreedyColoring`, for example. Factories such as `.greedy()` keep their names.
- `satisfiesDirac()` and `satisfiesOre()` need the Advanced trait, which is off by default. Add `traits: [.defaults, "Advanced"]` to your dependency to keep them.
- Adding an edge to a `WeightedGraph` also adds its missing endpoints. It used to do nothing and return `nil`.
- Use `checkedShortestDistances(from:weight:)` and `checkedLongestDistances(from:weight:)` for complete topological rows. A result type annotation can no longer switch between the topological pass and Dijkstra.
- The spanning tree and minimum cut strategies and the `Visits` sequences take `weight:` in place of `edgeWeight:`, as in `Kruskal(weight: .value)`.
- `MaxFlowResult` is now `MaximumFlowResult`, its `minCutEdges` is `cutEdges`, `LifelongPlanningPlanner` is `LPAStarPlanner`, and `CacheInOutEdges` is `IndexedEdgeStorage`.
- `result.isClique(vertices)` is now `result.contains(clique: vertices)`. It looks for a whole maximal clique in the saved result.
- `chromaticNumber` is now `colorCount`, `maximalCliqueSize` is `maximumCliqueSize`, and `cacheInOutEdges()` is `indexed()`.
- A partition keeps only the last occurrence of each vertex. Components and communities count empty groups when comparing and hashing results.
- Queries are named after their results. `colorGraph()` is now `coloring()`, `findCliques()` is `cliques()`, `detectCommunities()` is `communities()` and `orderVertices()` is `vertexOrder()`. The requirements of their strategy protocols have the same names.
- Hop counts and depths are `Int` everywhere. `withinHops(_:)`, `withinDepth(_:)`, `maxDepth:`, `throughDepth:` and the `depth()` of a visit used to take or return a `UInt`.
- `depth(of:)` on a breadth-first visit returns `nil` for a vertex that the search has not reached. It used to return a type of its own with `.reachable(depth:)` and `.unreachable`.
- `Path` is now `GraphPath`, so that it no longer clashes with the `Path` of SwiftUI in a file that imports both.
- Graph families say what they count. `CycleGraph(n: 5)` is now `CycleGraph(vertexCount: 5)`, `StarGraph` takes `leafCount:`, `WheelGraph` takes `spokeCount:`, `LadderGraph` takes `rungCount:`, and `CompleteBipartiteGraph` takes `leftCount:` and `rightCount:`. The `center` of a star is now its `hub`.
- An indexed tree takes `contains(vertex:)`, like every other graph. It used to be `contains(_:)`.
- `hasHamiltonianCycle(using:)` and `hasHamiltonianPath(using:)` take the search, as in `hasHamiltonianCycle(using: .backtracking())`. `using:` used to take Dirac's test, and all three strategies were required.
- Planarity checks, embeddings and drawings moved from the core to the Planarity trait, which is on by default. If your dependency lists its traits without `.defaults`, add `"Planarity"`.
- Scale-free graphs take `edgesPerVertex:` in place of `averageDegree:`. The same number gives the same graph.
- `makeVertexCollection(_:)` and `makeEdgeCollection(_:)` are gone. They only called the closure that you passed.
- A spanning forest exists even when its total weight does not fit the weight type. The `totalWeight` of a forest or tree is now optional and returns `nil` in that case.
- `erdosRenyi(edgeProbability:)` with a seeded generator returns another graph than before. The same generator state still repeats the graph.

### Added

- Display [graph diagrams](Examples/GraphDiagrams.md) with the optional `GraphsSwiftUI` product. Start with automatic placement or compose layouts for trees, networks, timelines and expandable clusters. Customize vertex and edge styles, minimize crossings, place labels around routes and annotations, highlight paths and animate routing changes. Add selection, pan and zoom, or [edit diagrams](Examples/GraphEditing.md) with snapping, alignment guides, edge reconnection and undo history. Try the [DiagramStudio sample app](Examples/README.md#explore-diagrams-on-macos) on macOS.
- Build a path from a starting vertex and an ordered sequence of edges with `GraphPath(from:edges:in:)`. A disconnected step returns `nil`.
- Reuse a base cost through any `EdgeProjectingGraph`, including views made with `withVertexProperty` and `withEdgeProperty`.
- Use `shortestPathSequence(from:to:)` for the fewest hops or pass `weight:` for the lowest cost. Both accept the same arguments as `allShortestPaths` and reconstruct only the paths you request.
- Use `allShortestPaths(from:until:)` to find every route with the fewest hops to any matching vertex.
- Find the best order for the stops on a route with `shortestRoute(from:to:visiting:weight:)`, or choose the algorithm with `.heldKarp(weight:)` and `.twoOpt(weight:)`. With a limit on each leg, two-opt can repair an initial order with missing legs. Use Held–Karp when you need to know whether a route exists.
- Find the edges to cut so that no cycle remains with `edgesBreakingCycles(weight:)`.
- Check whether one vertex can reach another with `hasPath(from:to:)`.
- Leave out the weight to use the stored edge value. Dijkstra and related strategies require a `NonnegativeWeight` such as `UInt` or `Nonnegative<Int>`. Validate signed weights with `Nonnegative(exactly:)`.
- Reuse a strategy with a default goal in `shortestPathSequence(from:to:using:)`. The explicit destination takes precedence over `.until`.
- Spell out `.bfs()` and `.dfs()` as `.breadthFirst()` and `.depthFirst()` if you prefer.
- Read `isComplete` on `Eccentricities` to tell an empty graph from an interrupted search.
- Pass just a weight to `shortestPaths(from:)`, `shortestDistances(from:)`, their versions for several sources, `diameter`, `radius` and `eccentricity(of:)`.
- Observe color assignments with `.observing(.colorAssigned) { assignment in … }` across all four coloring strategies. Custom event types can adopt `ColorAssignedEvent`.
- Check `CentralityResult.isComplete` before ranking vertices. Strategies can return `.incomplete` when they cannot compute every score.
- Guide A* by SIMD coordinates on every platform, with `.euclideanDistance(to:of:)` or `.manhattanDistance(to:of:)`. Both used to need an Apple platform.
- A custom `MaximalCliqueSequenceAlgorithm` can implement just `maximalCliques(in:)`. The same strategy now works with `cliques(using:)` by collecting its stream.
- Call `stronglyConnectedComponents()` without a strategy on graphs that list only outgoing edges.
- Read the earliest edge value with `roads[from: "SF", to: "LA"]`, replace or insert with `updateFirstEdge(from:to:value:)` and remove every parallel edge with `removeEdges(from:to:)`.
- Write a small `InlineGraph` or `WeightedGraph` as a dictionary literal.
- Build an `InlineGraph` or `WeightedGraph` from sequences of edges and optional vertices. Pass ranges, zipped pairs or single-pass iterators directly.
- Copy a view into a graph that you can edit with `InlineGraph(view)` or `WeightedGraph(view)`.
- Convert every value of a keyed graph with `mapEdgeValues(_:)` and `mapVertexValues(_:)`.
- A keyed graph with `NoValue` edges accepts a descriptor alone in `removeEdges(where:)`, just as `removeVertices(where:)` accepts a key alone for `NoValue` vertices.
- Remove everything that matches a condition with `removeEdges(where:)` and `removeVertices(where:)`. In an `AdjacencyList`, one call is much faster than a loop.
- Make those calls fast in your own storage by implementing `remove(edges:)` in an `EdgeStorage` and `remove(vertices:)` in a `VertexStorage`.
- Keep using `adjacentVertices(of:)` on an `AdjacencyGraph` after filtering, selecting, reversing, ordering, mirroring or making its edges undirected. Neighbors follow the view’s outgoing order. Reading successors or predecessors from a filtered row reuses the filter’s decision for each edge.
- Look up edges by their endpoints with `edge(from:to:)` in every graph and view, such as `AdjacencyList`, `InlineGraph`, `BipartiteAdjacencyList`, snapshots, products and `undirected()`. `edges(from:to:)` returns all parallel edges.
- Check whether a graph has a vertex with `contains(vertex:)`. Every graph that lists its vertices has it, not only `KeyedGraph` and trees.
- Read the number in a `Cost` with `finiteValue`, and compare a cost of any number type with a literal, as in `graph.diameter(using: .bfs()) == 2`.
- Custom strategies can pass `in: graph` when creating `ArticulationPointsResult` and `MinimumCutResult` to recognize either incidence of an undirected edge.
- Find a minimum cut with any weight that adds and compares, such as `Duration`. The same types work when reading `minimumCut` from a maximum flow.
- Find the element with the largest value in a property map with `max(by:)`.
- Add a vertex to any graph without using the result. Only `AdjacencyList` used to allow that without a warning.
- Connect the vertices of a `KeyedGraph` without passing an empty edge value.
- Use the vertices that `addEdges(providing:edges:)` creates. The call now returns them.
- Compare graphs with `==`. Compare paths, store them in a `Set` or use them as dictionary keys.
- Encode and decode `InlineGraph`, `WeightedGraph` and more keyed graphs with `Codable`.
- Pass a property key directly, as in `.property(Minutes.self)`, and write results into a dictionary through its `propertyMap`.
- Share `AdjacencyMatrix`, `BipartiteAdjacencyList`, `ParetoRoute` and `PathSolution` between tasks.
- Query one `ContractionHierarchy` or `LandmarkIndex` from several tasks. Strategies without closures, such as `Kosaraju`, can be shared too.
- Name the vertices and edges that a function accepts in angle brackets, as in `some VertexListGraph<String, SimpleEdge<String>>`.
- Print graphs, views, paths and search visits as readable text.
- Read in the compiler error what to do about signed weights in Dijkstra's algorithm, or about following a one-way graph backward.

### Fixed

- `@VertexField` and `@EdgeField` now offer fix-its to switch field kinds, replace `let` with `var`, add a type for simple literals, give optional fields a `nil` default or remove the macro from a computed property. Trailing comments on defaults no longer break the generated property key.
- Multi-source search now accepts `.dijkstra()`, `.uniformCostSearch()`, `.dial(maximumEdgeWeight:)` and `.zeroOneBFS()` with the graph’s stored edge weights.
- An interrupted `edges(from:to:)` lookup inside `withTaskCancellation` stops reading destinations and discards any partial matches.
- `indexingIncomingEdges()` scans each distinct source once, so repeated vertex listings no longer multiply incoming edges.
- Copying a graph with a single-pass vertex listing into an `InlineGraph` or `WeightedGraph` now keeps its edges.
- Missing search goals and adapters now produce compiler hints for `.until`, `.allPairs()`, `.traversal()` and `.recordingAllPredecessors()`. Whole-graph checks on a lazy graph suggest `withVertices(_:)`.
- With `withTaskCancellation`, a search visit returns `nil` if reading the predecessor is interrupted.
- `allPairs()` records `.infinite` for unreachable destinations even when a custom strategy lists only reachable vertices. A lookup outside the graph still returns `nil`.
- Saved shortest paths report completion, interruption or a negative cycle through `status`. Negative cycles invalidate distance lookups and all-pairs tables.
- `materialize(from:)` and `materialize(from:using:)` reuse the first row from each lazy edge provider. Copying used to lose edges when the provider could supply a row only once.
- `edgesBreakingCycles()` and its weighted overload find cycle-breaking edges on single-pass inputs by reading the vertex listing and each outgoing row once.
- Calling `removeValue(forKey:defaultValue:)` on a dictionary’s `propertyMap` now removes the key without evaluating or storing the fallback.
- When you mistype a member in a `map`, `filter`, `min` or `max` closure, Swift now points to the missing member. You can still pass a property map directly, as in `keys.min(by: costs)`.
- On graphs that check task cancellation, `vertexIndex()` and `edgeIndex()` discard an interrupted listing instead of returning positions for only part of the graph.
- Reading JSON, DOT or GraphML throws `SerializationError` and removes the imported vertices if the destination merges or replaces edges as it adds them. Use an adjacency list for parallel edges.
- Assigning to a computed vertex or edge property on a local copy now overrides the computation on that copy, including when you assign `nil`.
- `GraphFormatter` saves the values of weighted and keyed graphs in JSON, DOT and GraphML. It used to drop them.
- On graphs that check task cancellation, `vertexOrder(using:)` stops if the task is cancelled while indexing the sorted vertices. It discards the order and its positions together.
- JSON output includes all vertices and edges of a single-pass graph even when metadata is enabled. Counting them in advance could leave both arrays empty.
- Serializing a filtered or reversed `KeyedGraph` preserves the stored values of its visible vertices in JSON, DOT and GraphML.
- Reading JSON keeps a byte order mark (U+FEFF) at the start of a name or value. Without it, two names could become the same.
- `minimumCostFlow` finishes when costs are decimal numbers. It could run forever.
- `minimumCostFlow`, `minimumCut` and `minimumSpanningTree` no longer crash when the sum of a candidate that they discard does not fit the number type.
- Comparing two `MinimumCutResult` values now counts repeated crossing edges. Edge order still does not matter.
- `minimumCut` finds the lightest cut of a directed graph, such as a `WeightedGraph`, without `undirected()`. It used to follow each edge in one direction only and could return a heavier cut.
- Eulerian path and cycle queries count each vertex once. Repeating a vertex in the listing could rule out a valid trail.
- Borůvka's algorithm reports each edge once, as either added or skipped. It used to report some edges of the tree as skipped too.
- Prim's algorithm finds the minimum spanning tree of a directed graph, such as a `WeightedGraph`, like Kruskal and Borůvka. It used to follow each edge in one direction only and could return a heavier tree or `nil`.
- `.dag(weight:)` and `longestPath(weight:)` return `nil` when the total does not fit the number type, like every other route search. They used to return a route without a usable cost.
- Topological sorts and generations schedule each vertex once. Repeating a vertex in the listing could produce duplicate jobs or a false cycle.
- On Swift 6.2 and later, appending to a vertex or edge property on an `AdjacencyMatrix` can reuse the collection’s storage, as it does on an `AdjacencyList`.
- The Hungarian algorithm finds the assignment even when a sum along the way does not fit the number type. It used to stop the program.
- On custom undirected graphs, `maximumFlow`, `minimumCostFlow` and flow verification count each parallel edge once per direction, even when equal edges are listed in opposite directions.
- `maximumFlow` and `minimumCostFlow` use each edge of an undirected graph in either direction. They used to follow the direction in which the base graph stores the edge and could find too little flow.
- Bidirectional Dijkstra, contraction hierarchies, Johnson and Floyd–Warshall add up costs in travel order, so rounding no longer changes the cost of a route.
- Bellman–Ford, SPFA, Johnson and Floyd–Warshall find routes when rounding makes a free cycle look negative. They could return no route at all.
- Calling `shortestDistances` directly with an observer and a map now uses the strategy’s distance writer, even when it can also build a predecessor tree.
- Adding a literal to a `Cost<UInt>`, as in `cost + 2`, compiles with every Swift version. Swift 6.2 and earlier called it ambiguous.
- Custom coloring strategies that return `GraphColoring(vertexColors:vertices:isProper:)` now clear stale colors for listed but uncolored vertices in a reused property map.
- A `GridGraph` with a nonpositive width or height has zero vertices. Checking membership and creating a vertex map now work on these empty grids.
- Coloring with a small palette such as `NamedColor` no longer crashes when the colors run out. The vertices left over stay uncolored, and `isProper` is `false`.
- `isIsolated(vertex:)` no longer checks the entire graph for symmetry. Interrupted degree reads no longer classify a vertex as isolated, a source or a sink.
- `isLeaf(vertex:)` on a rooted tree checks for no children, like `isLeaf(_:)`. It used to call a root with one child a leaf, and the only vertex of a tree not a leaf.
- `CliqueDetectionResult` counts a vertex once per clique, even when a custom strategy repeats it. Equality accounts for how many times each clique occurs.
- `communities()` joins whole communities when that improves the modularity, as the Louvain method does. It used to stop after moving single vertices and returned many small groups, such as 3,325 instead of 67 in a network with 100 planted ones.
- Rankings list tied vertices in graph order. Color groups follow assignment order, including when DSatur gives a higher-degree vertex priority. The order used to change from run to run.
- Inside `withTaskCancellation`, an interrupted vertex lookup now returns `false`. An induced subgraph also stops listing vertices and discards a crossing if checking its endpoint cancels the task.
- Repeating a vertex in the listing no longer makes a connected graph report infinite eccentricity, radius or diameter. Each distinct source is searched once.
- Calling a strategy’s `shortestPath` or `allShortestPaths` with a destination now uses its point-to-point implementation even when you omit `observation:`.
- `sorted(by:)` reads a property map once per element in input order. It used to read both values again for every comparison.
- Searches and views stop cleanly when their task is cancelled. Some returned partial results.
- The events of a Hamiltonian search add up to the path that it returns. A start that led nowhere never left the path.
- Bipartite views now discard interrupted partition lookups and stop calling vertex filters when a task is cancelled inside `withTaskCancellation`.
- Memoized graphs no longer crash or return outdated edges when hashing a vertex changes the cache.
- `complement()` gives no edges to vertices that are not in the graph.
- A reversed induced subgraph no longer lists the edges of vertices that a filter hides.
- Restoring a saved contraction hierarchy rebuilds it if its ranks or shortcuts are invalid.
- The DOT reader follows Graphviz when a file uses a subgraph name more than once.
- GraphML files over 10 MB load on Linux.
- GraphML keeps the values of properties that share a name. JSON and DOT refuse to export them, because one would overwrite the other.
- Reading a damaged GraphML file on Linux throws an error. It could load part of the graph or crash.
- An import that fails removes the vertices it added.

### Performance

- `distanceRows(using:)` reads one source per request when you apply `distancesOnly()` to BFS, Dijkstra, uniform-cost search, Dial or 0–1 BFS. It used to read the whole vertex list before returning the first row.
- Betweenness centrality reuses storage for path counts and dependencies across sources when you supply a search with `recordingAllPredecessors()`.
- On Swift 6.2 and later, appending to a collection through a dictionary property map, a grid vertex map or a collection field map can reuse the stored buffer.
- Louvain skips unchanged neighborhoods on later passes at each level of community detection.
- Swift can specialize far more algorithms and views for the graph types in your app.
- `vertexIndex()` and `edgeIndex()` keep expected constant-time lookups after removals leave gaps in descriptor numbers.
- `GridGraph.edgeCount` takes constant time, even on grids too large to enumerate.
- Following the edges of a default `AdjacencyList` takes less than half the time.
- Looking up a vertex or edge in a set or dictionary takes about half the time, and algorithms do that at every step. Breadth-first and depth-first search, Dijkstra's algorithm and most others take a quarter to a half less time on adjacency lists, adjacency matrices, keyed graphs and grids.
- Reading and changing the properties of a vertex or edge takes about half the time. So does Dijkstra's algorithm when its weights are properties.
- Removing a vertex with many edges is much faster in keyed graphs, adjacency matrices and adjacency lists.
- `minimumCut(weight:)` takes less than a quarter of the time.
- `contractionHierarchy(weight:)` takes less than half the time for grids and other graphs with many routes. With 1,600 vertices and 6,400 random edges it takes 0.6 s instead of 3.6 s.
- `edgesBreakingCycles()` stays fast where thousands of vertices reach each other. With 32,000 vertices and 128,000 edges it takes 3 s instead of 40 s.
- `minimumCut(weight:)` scales to larger sparse graphs. With 1,600 vertices and 6,400 edges it takes 0.6 s instead of 1.5 s.
- Unobserved `.closeness()` searches skip vertices that cannot reach the whole graph when an incoming edge check or an earlier search proves their score is zero.
- Algorithms that add up integer weights skip a type lookup for each sum. Floyd–Warshall and Johnson take about a quarter less time with `Int` weights.
- Bellman–Ford takes less than half the time, and a tenth in some large graphs. SPFA and Floyd–Warshall take less time too, and so does Johnson with negative decimal costs.
- `minimumCostFlow` uses Dijkstra with vertex potentials for integer costs and other costs that can be shifted exactly.
- Yen's algorithm reuses edge prices and bounds on the remaining cost when ranking alternative paths. Paths of equal cost can come in a different order.
- `isIsomorphic(to:)` and `findIsomorphism(to:)` finish quickly on sparse graphs such as grids, cycles and trees. Comparing two grids of 100 vertices could take more than 20 seconds.
- Removing a vertex or an edge from an `AdjacencyList` takes a small fraction of the time. With 20,000 vertices and 100,000 edges, removing a vertex takes 0.1 ms instead of 9 ms. Building the graph takes about a third less time.
- `AdjacencyMatrix` uses one bit per cell. Reading a vertex’s in-degree takes the same time as reading its out-degree, and listing incoming edges skips empty groups of cells.
- Every query and edit of an `AdjacencyMatrix` takes less time. Following the outgoing edges of 2,000 vertices with 16,000 edges takes a fortieth of the time.
- Looking up an edge in `complement()` checks at most one edge in the original graph.
- Comparing two clique results and calling `contains(clique:)` take much less time.
- Reading DOT, GraphML and JSON takes less time.
- Hamiltonian searches give up on a path as soon as it cuts off a vertex. Finding out that a 5×5 grid has no Hamiltonian cycle takes 0.15 s instead of 12 s.
- `erdosRenyi(edgeProbability:)` draws one random number per edge instead of one per pair of vertices. With the default generator on Linux, a graph of 4,000 vertices with 4 edges for each takes 18 ms instead of 3.6 s.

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
