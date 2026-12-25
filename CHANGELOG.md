# Changelog

Changes that affect people who use Swift Graphs, newest first. [Add an entry](CONTRIBUTING.md#changelog) when your change is one of them.

## Unreleased

The [migration guide](https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md) shows how to update code that the changes below affect.

### Changed

- `adjacentVertices(of:)` lists the destinations of outgoing edges on every graph. Adjacency lists, adjacency matrices and keyed graphs used to include the sources of incoming edges. Use `weakNeighbors(of:)` for both directions.
- Events can gain cases in any release. End a `switch` over an event with `default` or `@unknown default`.
- Each algorithm has one public type. `BellmanFordShortestPath` is now `BellmanFord`, for example. Instead of running `Kosaraju(on: graph)`, query the graph with `graph.stronglyConnectedComponents(using: .kosaraju())`.
- Adding an edge to a `WeightedGraph` also adds its missing endpoints. It used to do nothing and return `nil`.
- `chromaticNumber` is now `colorCount`, `maximalCliqueSize` is `maximumCliqueSize`, and `cacheInOutEdges()` is `indexed()`.
- Scale-free graphs take `edgesPerVertex:` in place of `averageDegree:`. The same number gives the same graph.
- A spanning forest exists even when its total weight does not fit the weight type. Reading `totalWeight` then stops the program.

### Added

- Find the best order for the stops on a route with `shortestRoute(from:to:visiting:weight:)`, or choose the algorithm with `.heldKarp(weight:)` and `.twoOpt(weight:)`.
- Find the edges to cut so that no cycle remains with `edgesBreakingCycles(weight:)`.
- Check whether one vertex can reach another with `hasPath(from:to:)`.
- Leave out the weight to use the stored edge value, as in `.dijkstra()`.
- Pass just a weight to `shortestPaths(from:)`, `shortestDistances(from:)`, their versions for several sources, `diameter`, `radius` and `eccentricity(of:)`.
- Call `stronglyConnectedComponents()` without a strategy on graphs that list only outgoing edges.
- Read, replace, add or remove the edge between two vertices with `roads[from: "SF", to: "LA"]`.
- Write a small `InlineGraph` or `WeightedGraph` as a dictionary literal.
- Build a `WeightedGraph` from any sequence of edges, and list isolated vertices when you create an `InlineGraph`.
- Copy a view into a graph that you can edit with `InlineGraph(view)` or `WeightedGraph(view)`.
- Convert every value of a keyed graph with `mapEdgeValues(_:)` and `mapVertexValues(_:)`.
- Remove everything that matches a condition with `removeEdges(where:)` and `removeVertices(where:)`.
- Look up edges by their endpoints in an `InlineGraph` or `AdjacencyList` with `edge(from:to:)`. Every graph with that lookup and outgoing edges also has `edges(from:to:)` for parallel edges.
- Connect the vertices of a `KeyedGraph` without passing an empty edge value.
- Use the vertices that `addEdges(providing:edges:)` creates. The call now returns them.
- Compare graphs with `==`. Compare paths, store them in a `Set` or use them as dictionary keys.
- Encode and decode `InlineGraph`, `WeightedGraph` and more keyed graphs with `Codable`.
- Pass a property key directly, as in `.property(Minutes.self)`, and write results into a dictionary through its `propertyMap`.
- Share `AdjacencyMatrix`, `BipartiteAdjacencyList`, `ParetoRoute` and `PathSolution` between tasks.
- Print graphs, views, paths and search visits as readable text.
- Read in the compiler error what to do about signed weights in Dijkstra's algorithm, or about following a one-way graph backward.

### Fixed

- `GraphFormatter` saves the values of weighted and keyed graphs in JSON, DOT and GraphML. It used to drop them.
- `minimumCostFlow` finishes when costs are decimal numbers. It could run forever.
- `minimumCostFlow`, `minimumCut` and `minimumSpanningTree` no longer crash when the sum of a candidate that they discard does not fit the number type.
- Bidirectional Dijkstra, contraction hierarchies, Johnson and Floyd–Warshall add up costs in travel order, so rounding no longer changes the cost of a route.
- Rankings and color groups list tied vertices in graph order. The order used to change from run to run.
- Searches and views stop cleanly when their task is cancelled. Some returned partial results.
- Memoized graphs no longer crash or return outdated edges when hashing a vertex changes the cache.
- `complement()` gives no edges to vertices that are not in the graph.
- A reversed induced subgraph no longer lists the edges of vertices that a filter hides.
- Restoring a saved contraction hierarchy rebuilds it if its ranks or shortcuts are invalid.
- The DOT reader follows Graphviz when a file uses a subgraph name more than once.
- GraphML keeps the values of properties that share a name. JSON and DOT refuse to export them, because one would overwrite the other.
- An import that fails removes the vertices it added.

### Performance

- Swift can specialize far more algorithms and views for the graph types in your app.
- Following the edges of a default `AdjacencyList` takes less than half the time.
- Removing a vertex with many edges is much faster in keyed graphs, adjacency matrices and adjacency lists.
- Reading DOT, GraphML and JSON takes less time.

## [0.12.0](https://github.com/tevelee/swift-graphs/releases/tag/0.12.0) - 2026-12-19 — Binary trees, reusable search goals and graph indexes

## [0.11.0](https://github.com/tevelee/swift-graphs/releases/tag/0.11.0) - 2026-12-16 — Trees, forests and route planning

## [0.10.0](https://github.com/tevelee/swift-graphs/releases/tag/0.10.0) - 2026-12-13 — Resumable searches, memoized paths and traversal policies

## [0.9.0](https://github.com/tevelee/swift-graphs/releases/tag/0.9.0) - 2026-12-13 — Keyed graphs, type-safe path costs and general graph matching

## [0.8.0](https://github.com/tevelee/swift-graphs/releases/tag/0.8.0) - 2026-12-06 — Pluggable search strategies and caller-owned property maps

## [0.7.0](https://github.com/tevelee/swift-graphs/releases/tag/0.7.0) - 2026-12-06 — Sendable graph views and reachability over noncopyable storage

## [0.6.2](https://github.com/tevelee/swift-graphs/releases/tag/0.6.2) - 2026-12-06

## [0.6.1](https://github.com/tevelee/swift-graphs/releases/tag/0.6.1) - 2026-12-06

## [0.6.0](https://github.com/tevelee/swift-graphs/releases/tag/0.6.0) - 2026-12-05

## [0.5.0](https://github.com/tevelee/swift-graphs/releases/tag/0.5.0) - 2026-05-31

## [0.4.0](https://github.com/tevelee/swift-graphs/releases/tag/0.4.0) - 2025-10-20 — Redesign

## [0.0.1](https://github.com/tevelee/swift-graphs/releases/tag/0.0.1) - 2024-09-29 — Initial release
