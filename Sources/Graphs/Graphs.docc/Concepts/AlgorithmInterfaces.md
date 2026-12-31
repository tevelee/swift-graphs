# Algorithm Interfaces

Choose a strategy, configure it and implement your own algorithms.

## Overview

For algorithms with both collected and incremental answers, select the result
on the graph. For example, `graph.allShortestPaths(from: a, to: b)` returns
an array and `graph.lazy.allShortestPaths(from: a, to: b)` yields one tied route
at a time. The `using:` argument selects a strategy that supports the chosen
result. See <doc:LazyQueries> for the calls and <doc:UnderstandingLaziness>
for the cost of each request.

An algorithm protocol describes one operation on a graph. For example, ``ShortestPathAlgorithm`` asks for a route between two vertices. You can choose a built-in strategy or supply your own. The examples below run independently with the Full trait.

## Choose the scope of a search

A dispatcher needs the nearest depot for a delivery. With several starting
vertices, the search keeps the best distance from **any** of them. A table
answers a different question by keeping a separate distance for **each** origin.

```swift
import Graphs

let roads = InlineGraph(edges: [
    ("North", "Market"), ("Market", "Pier"), ("South", "Pier")
])
let depots = ["North", "South"]
let nearest = roads.shortestDistance(fromAnyOf: depots, to: "Pier")
precondition(nearest == 1)

let north = roads.shortestPaths(from: "North")
precondition(north.distance(to: "Market") == .finite(1))
precondition(north.distance(to: "Pier") == .finite(2))
precondition(north.path(to: "Pier")?.vertices == ["North", "Market", "Pier"])

let table = roads.shortestPathsForAllPairs(repeating: .bfs())
precondition(table.distance(from: "North", to: "Pier") == .finite(2))
precondition(table.distance(from: "South", to: "Pier") == .finite(1))
let south = table.shortestPaths(from: "South")
precondition(south?.path(to: "Pier")?.vertices == ["South", "Pier"])
```

All three queries count hops in Core. Keep the single-source result for
repeated questions about North. To scan origins until one meets a condition,
use `roads.lazy.shortestDistancesForAllPairs(repeating: .bfs())`. To reconstruct
routes as well, choose `roads.lazy.shortestPathsForAllPairs(repeating: .bfs())`.
See <doc:ReusingResults> for the storage costs of each choice.

## Choose a strategy at the call site

Choose what to minimize. With no weight, `shortestPath(from:to:)` finds the fewest edges. The direct train takes 45 minutes. A change at Park gets you to the airport in 30 minutes. Pass the travel time as `weight:` to find the fastest route. For nonnegative costs this selects Dijkstra, which you can also request explicitly.

```swift
import Graphs

let trains = WeightedGraph<String, UInt>(edges: [
    ("Center", "Airport", 45), ("Center", "Park", 10), ("Park", "Airport", 20)
])
let direct = trains.shortestPath(from: "Center", to: "Airport")
let fastest = trains.shortestPath(from: "Center", to: "Airport", weight: .value)
let explicit = trains.shortestPath(from: "Center", to: "Airport", using: .dijkstra(weight: .value))
precondition(direct?.vertices == ["Center", "Airport"])
precondition(fastest?.vertices == ["Center", "Park", "Airport"])
precondition(fastest?.vertices == explicit?.vertices)
```

Use `using:` when you need a specific strategy, configuration or observer. Swift infers the graph and compatible strategy family from the operation. For example, `.dijkstra(weight:)` saves a predecessor tree in `shortestPaths` and produces lazy visits in `search`. Chain modifiers on the strategy before passing it in. See <doc:ObservingAlgorithms> for examples.

Uniform-cost search also shares its result, event, event selectors and priority item types with Dijkstra.

Chaining `filterVertices` and `filterEdges` now infers a single view. Use `.base` to access the original graph and call `costFromBase` once. To keep an intermediate view, specify the nested result type explicitly, for example `FilteredGraphView<FilteredGraphView<Roads>>`.

## Customize a decision inside a strategy

A greedy coloring gives each vertex the first color its neighbors have left free. Changing the order can change how many colors you use. Run `swift run --traits Analysis StrategyChoices` to compare two orders on the chain A → B → C → D.

@Snippet(path: "Graphs/Snippets/StrategyChoices")

The priority closure puts A and D first. They share a color. B needs a second color, and C now sees both colors on its neighbors. The degree ordering starts with B and C, so the two endpoints can reuse those two colors.

Use `ordered(by:)` when you already have a rule for comparing two vertices. Use `ordered(using:)` when the graph determines the order. The latter accepts the same strategies as `vertexOrder(using:)`.

The tree check combines two independent choices. The graph supplies the vertex and edge types, and each argument to `.composite` selects its own algorithm family. Try changing just `cyclicAlgorithm:` to `.dfs()`. The check still uses BFS for connectivity. The tree check alone is available in core.

### Choose a modifier by the decision it changes

| Decision | Example | Trait |
| --- | --- | --- |
| Which ready task runs next? | `.kahn().prioritizing(by: <)` | Connectivity |
| Which Hamiltonian successor should be tried first? | `.backtracking().orderingCandidates(by: .degreeBased)` | Tours |
| Which groups are large enough and include a member? | `.bronKerbosch().minimumSize(4).containing(member)` | Cliques |
| Which neighbors contribute to refinement? | `.weisfeilerLehman().includingIncomingEdges()` | Isomorphism |
| Which vertices receive restart probability? | `.pageRank().personalized(by: weights)` | Analysis |
| Which distances determine centrality? | `.harmonic(using: .bfs())` | Analysis |
| Which paths contribute to betweenness? | `.betweenness(using: .bfs().recordingAllPredecessors())` | Analysis |
| Which links carry more influence? | `.pageRank().weighted(by: .edge { clicks[$0] })` | Analysis |
| Which vertices move first? | `.louvain().ordered(using: .sorted(by: precedes))` | Analysis |
| Which vertex wins a saturation and degree tie? | `.dsatur().breakingTies(by: precedes)` | Analysis |
| Which equal-cost edge comes first? | `.prim(weight: cost).breakingTies(by: preferred)` | Optimization |
| Which labels must a mapping preserve? | `.vf2().matchingVertices(sameKind).matchingEdges(sameLabel)` | Isomorphism |
| Which directed links count toward a clique? | `.bronKerbosch().requiringReciprocalEdges()` | Cliques |
| Which path extensions are legal? | `.dfs(maxLength: 8).allowingTraversal(legalTurn)` | Pathfinding |
| Which agent may move or wait? | `.conflictBasedSearch(maximumSteps: 30).allowingMove(permitted)` | Routing |
| Which embedding supplies the drawing? | `.chrobakPayne().embedding(using: .leftRight())` | Core |
| How likely is a link for each pair? | `.independentEdges(probability)` | Generation |
| How should each node look? | `.dot().nodeAttributes(style)` | Serialization |
| Which residual path carries the next increment of flow? | `.fordFulkerson(capacity: capacity).augmentingPaths(using: .dfs())` for integral capacities | Optimization |

A modifier can return a different strategy type. For example, choosing a greedy order produces sequential coloring, and personalizing PageRank makes the query throwing. Apply algorithm-specific choices before attaching observers. See <doc:AlgorithmsCatalog> for the options and requirements of each family.

## Common Algorithm Families

Swift Graphs defines several algorithm protocol families:

### Shortest Path Algorithms

``ShortestPathAlgorithm`` produces a path for one pair of endpoints. The graph determines the vertex and edge types. The cost belongs to the strategy.

- `.bfs()` minimizes edge count.
- `.dijkstra(weight:)` minimizes a nonnegative cost.
- `.aStar(weight:heuristic:)` adds an estimate of remaining cost.
- `.bellmanFord(weight:)` accepts negative edges.
- For many pairs, consider `shortestPathsForAllPairs(using:)` with Johnson or Floyd–Warshall.

When only the cost is needed, use `shortestDistance`. Dijkstra stops at the first qualifying vertex it settles. A* also accepts a goal predicate when its heuristic estimates the distance to the nearest goal.

```swift
import Graphs

let trains = InlineGraph(edges: [("Depot", "Junction"), ("Junction", "Terminal")])
let fare = trains.shortestDistance(from: "Depot", to: "Terminal", weight: .nonnegative(.uniform(3)))

let nearest = trains.shortestDistance(
    from: "Depot", until: { $0 == "Junction" || $0 == "Terminal" },
    using: .dijkstra(weight: .nonnegative(.uniform(3)))
)
precondition(fare == 6 && nearest == 3)
```

### Choosing how much search to retain

Use `shortestDistance` for one cost and `shortestDistances` for a map of costs. Use `shortestPath` for one route and `shortestPaths` to save a predecessor tree. For a stream of destinations, `search(from:using:).settledPaths()` resumes one BFS, Dijkstra or uniform-cost search. See <doc:ReusingResults> for a worked example and cache invalidation rules.

### Adapting a strategy you already have

Use the native `.bfs()` or `.dijkstra(weight:)` strategy in a distance query to avoid building a predecessor tree. If your strategy only implements ``SingleSourceShortestPathAlgorithm``, `distancesOnly()` copies its finite labels into the requested storage. Use `graph.shortestPathsForAllPairs(repeating: strategy)` to run it once per listed vertex. Use `strategy.allPairs()` when another function needs a ``ShortestPathsForAllPairsAlgorithm`` value. The table stores a distance for every pair of listed vertices. A complete row can omit unreachable destinations and the table fills them with `.infinite`. A destination outside the graph returns `nil`. To avoid storing a quadratic table, consume one row at a time with `shortestPathRows(using:)`.

```swift
import Graphs

let routes = InlineGraph(edges: [(0, 1), (1, 2)])
let strategy = BellmanFord<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
let costs = routes.shortestDistances(from: 0, using: strategy.distancesOnly())
let table = routes.shortestPathsForAllPairs(repeating: strategy)
precondition(costs[2] == -2 && table.distance(from: 0, to: 2) == .finite(-2))
```

A negative cycle leaves the distance projection empty or invalidates the entire repeated table. If you need to diagnose a cycle, keep the single-source result and check `hasNegativeCycle`. You can pass a configured BFS directly to each operation. Each call starts a fresh search with the same rules.

```swift
import Graphs

let routes = InlineGraph(edges: [(0, 1), (1, 2)])
let local = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().withinHops(1)
let stops = routes.traverse(from: 0, using: local).vertices
let nearby = routes.shortestPaths(from: 0, using: local)
let connections = routes.shortestPathsForAllPairs(repeating: local)
precondition(stops == [0, 1] && nearby.distance(to: 1) == .finite(1))
precondition(connections.distance(from: 0, to: 2) == .infinite)
```

Use `kShortestPaths(from:to:k:using:)` with Yen for ranked alternatives. Bellman–Ford and SPFA build a single-source tree. Johnson and Floyd–Warshall compute the whole table, so keep that table when you need several routes.

### Traversal Algorithms

``TraversalAlgorithm`` collects vertices and edges in a ``TraversalResult``. Use `.bfs()` for level order or `.dfs(order:)` for a particular depth-first order.

```swift
import Graphs

let modules = InlineGraph(edges: [("App", "UI"), ("UI", "Core")])
let result = modules.traverse(from: "App", using: .dfs(order: .preorder))
precondition(result.vertices == ["App", "UI", "Core"])
```

Use `traversal()` to collect the vertices and edges a search examines, in event order. For weighted searches, `traversal(edges: .relaxed)` collects every improvement. Two edges to the same vertex can both appear if the second one improves the first offer.

```swift
import Graphs

let trains = WeightedGraph<String, UInt>(edges: [
    ("Center", "Airport", 45), ("Center", "Park", 10), ("Park", "Airport", 20)
])
let result = trains.traverse(
    from: "Center",
    using: .dijkstra(weight: .value).traversal(edges: .relaxed)
)
precondition(result.edges.count == 3)
```

For greedy best-first traversal, `.bestFirst(heuristic: estimate)` uses A* with zero edge costs, ranks vertices by the estimate alone and collects relaxed edges.

### Bipartite graphs

Use `graph.bipartition(using: .bfs())` or `graph.bipartition(using: .dfs())` to collect both sides in discovery order. Each weak component starts on the left. Edges constrain both endpoints regardless of direction. An odd cycle or a self-loop makes the partition invalid and the call returns `nil`. Use `isBipartite(using:)` to check the same coloring without collecting the two arrays.

For matching, pass the strategy through to `graph.bipartiteView(using: .dfs())`. When the data already assigns each vertex a role, use `graph.bipartiteView { isWorker($0) ? .left : .right }`. The view validates the proposed sides and lets you use the original descriptors with the matching result.

A custom strategy can report sides saved from a previous run. For example,
a new edge between two vertices on the left invalidates the old assignment.
`bipartiteView(using:)` checks that every listed vertex, including each isolate,
appears exactly once and that every edge crosses between sides. It preserves
the proposed order within each side. Built-in BFS and DFS check edges as they
color. A custom strategy needs to leave the graph readable for validation.
Use `snapshot()` first for single-pass inputs with hashable edge descriptors.

### Search Algorithms

``SearchAlgorithm`` produces a lazy sequence. For example, `.bfs()` selects ``BreadthFirstSearch``, which returns a ``BreadthFirstSearchVisits`` sequence. Inspect each visit and stop when you have enough information.

```swift
import Graphs

let chain = InlineGraph(edges: [(0, 1), (1, 2)])
for visit in chain.search(from: 0, using: .bfs()) {
    print(visit.currentVertex)
    if visit.currentVertex == 1 { break }
}
```

### Share a strategy between search and traversal

A configured BFS or DFS can supply both operations. Each call starts a fresh search with the same limits and traversal rules. For example, a dependency viewer can stop at the first finished module or collect the complete build order on an acyclic dependency graph.

```swift
import Graphs

let modules = InlineGraph(edges: [("App", "UI"), ("UI", "Core")])
let order = OrderedDepthFirstSearch<InlineGraph<String, SimpleEdge<String>>>(order: .postorder)
var visits = modules.search(from: "App", using: order).makeIterator()
let first = visits.next()
let all = modules.traverse(from: "App", using: order).vertices
precondition(first == "Core" && all == ["Core", "UI", "App"])
```

| Strategy | `search` yields | `traverse` collects |
| --- | --- | --- |
| `.bfs()` | Visits in hop order | Level order |
| `.dfs()` | A snapshot when each vertex finishes | Preorder |
| `.dfs(order: .postorder)` | Vertices in finish order | Postorder |
| `.iterativelyDeepeningDFS()` | Each vertex's first finish snapshot | First discoveries across passes |

Iterative deepening starts a new DFS at each depth. Search observers see discoveries on every pass. Traversal observers see each vertex discovered once, when it first joins the traversal.

BFS, DFS, Dijkstra and A* snapshots conform to ``SearchTreeVisit``. Read `visit.source`, `visit.currentVertex` and `visit.vertices(in: graph)` the same way for all four. At the root, `visit.predecessorEdge(of: visit.currentVertex)` returns `nil`.

A DFS snapshot exposes `discoveryTime(of:)` and `finishTime(of:)`. An A* snapshot reports the distance traveled through `gScore(of:)`.

A DFS tree can reach a vertex by a longer route first. Its depth measures the path in that tree. BFS establishes minimum hop counts, so it can also supply `shortestPaths(from:using:)` and `settledPaths()`. Pass BFS directly to the single-source operation.

### Coloring Algorithms

Use ``ColoringAlgorithm`` with the Analysis trait. Start with `coloring()` for greedy coloring. Choose `.greedy().ordered(by:)` or `.greedy().ordered(using:)` to change the vertex order. The `.sequential(orderUsing:)` factory accepts the same ordering strategies. For a saturation-based choice use `.dsatur()`, and for Welsh–Powell use `.welshPowell()`.

```swift
import Graphs

let triangle = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
let coloring = triangle.coloring(using: .dsatur())
precondition(coloring.colorCount == 3)
```

Use `coloring(storingIn:using:)` to write the assigned colors into a vertex map and receive a ``ColoringSummary`` with the color count and validity.

### Connected Components Algorithms

With Connectivity, a ``ConnectedComponentsAlgorithm`` groups vertices
that can reach one another when you ignore edge direction. Choose `.dfs()`
to explore each component or `.unionFind()` to join the endpoints of each edge.

```swift
import Graphs

let roads = InlineGraph(edges: [(0, 1), (2, 1), (3, 4)])
let components = roads.connectedComponents(using: .unionFind())
precondition(components.componentCount == 2)
precondition(components.vertexToComponent[0] == components.vertexToComponent[2])
```

### Articulation Points Algorithms

An ``ArticulationPointsAlgorithm`` finds vertices and edges whose removal
splits a component. With Connectivity, Tarjan’s algorithm finds both in
one depth-first traversal. On a chain, both links are bridges and only
the middle vertex is a cut vertex. Tarjan can traverse each link from
either endpoint, so this example needs only one edge per link.

```swift
import Graphs

let chain = InlineGraph(edges: [(0, 1), (1, 2)])
let result = chain.articulationPoints(using: .tarjan())
precondition(result.cutVertices == [1] && result.bridges.count == 2)
```

### Minimum Spanning Tree Algorithms

With Optimization, choose a ``MinimumSpanningTree`` when you need one
connected component. Choose a ``MinimumSpanningForest`` to keep every
component, including isolates. Both expose the selected links as a graph.

```swift
import Graphs

let network = WeightedGraph<String, Int>(edges: [("A", "B", 3), ("C", "D", 5)])
let depot = "A"
let forest = network.minimumSpanningForest(weight: .value)
let local = network.minimumSpanningTree(using: .prim(weight: .value).startingAt(depot))
let merged = network.minimumSpanningForest(using: .boruvka(weight: .value))
precondition(local?.totalWeight == 3)
precondition(forest.totalWeight == 8 && merged.totalWeight == forest.totalWeight)
```

A ``MinimumSpanningTreeAlgorithm`` selects a single tree. Giving Prim a start
vertex chooses the component to span. Prim checks membership in the vertex
list before growing the tree, which can take O(V) time. A missing depot
returns nil. An isolated depot yields a one-vertex tree with cost zero.
The result has no designated root.
Use `local?.rooted(at: depot)` to orient it.

A ``MinimumSpanningForestAlgorithm`` also spans the entire graph, including
isolated vertices. Kruskal, Borůvka and Prim without a start vertex support
both queries. The default tree query runs the forest selection once and
returns nil unless the graph has exactly one component.

Kruskal, Borůvka and both forms of Prim conform to ``SpanningTreeEdgesAlgorithm``.
Use `spanningTreeEdges(using:)` to consume one accepted edge at a time.

### Minimum Cut Algorithms

With Optimization, a ``MinimumCutAlgorithm`` separates a graph into two
nonempty sets with the smallest possible total weight of crossing edges.
Stoer–Wagner treats each link as undirected and requires nonnegative weights.
The lightest cut here separates C from both A and B. Either side can
be `partitionA`. A graph with fewer than two vertices has no such cut.

```swift
import Graphs

let network = WeightedGraph<String, UInt>(edges: [
    ("A", "B", 8), ("B", "C", 2), ("A", "C", 1)
])
let cut = network.minimumCut(using: .stoerWagner(weight: .value))
precondition(cut?.cutWeight == 3 && cut?.cutEdges.count == 2)
if let cut {
    precondition(cut.partitionA == ["C"] || cut.partitionB == ["C"])
}
```

A vertex list and outgoing rows suffice for both `minimumCut(weight:)` and
`minimumCut(using: .stoerWagner())` on a graph with stored weights. The result
keeps crossing edges in edge-list order when available. Otherwise, it follows
vertex order and the order within each outgoing row. For an undirected link,
the earlier endpoint supplies the representative and `isCutEdge(_:)` recognizes
both directions. Parallel links count separately. Loops never cross a cut.

## Creating Custom Algorithms

Conform a type to the protocol of the operation, and give it a factory so that callers can write it like a built-in strategy. Run `swift run CustomAlgorithm` to try this one.

@Snippet(path: "Graphs/Snippets/CustomAlgorithm")

- `Graph` asks only for the capabilities the search uses. Outgoing edges are enough here, so the strategy also works with a ``LazyIncidenceGraph``. The dictionaries need hashable vertices.
- ``NonnegativeWeight`` keeps out weights that the search cannot handle. Callers mark a signed cost with ``CostDefinition/nonnegative(_:)``. This example uses fixed-width integer distances. It skips a sum that overflows because every remaining edge adds a nonnegative cost.
- `Event` describes the steps an observer can follow. A strategy without any uses `Never`.
- The factory returns `Self where Self == …`, which lets Swift find it behind the leading dot.

To add an algorithm to the library itself, continue with <doc:AddingAnAlgorithm>.

## Algorithm Selection Strategies

Each strategy has its own type, so a function cannot return one or the other as `some ShortestPathAlgorithm`. Choose around the call instead.

### Based on Graph Properties

Suppose a fare can include a rebate. When the data source guarantees
nonnegative fares, Dijkstra can stop as soon as it settles the destination.
Use Bellman–Ford when a fare can be negative. Both branches return the
same path type. `.nonnegative` is a promise about every edge the strategy
can encounter.

```swift
import Graphs

typealias Fares = WeightedGraph<String, Int>

func route(in graph: Fares, allowsRebates: Bool) -> PathIn<Fares>? {
    if allowsRebates {
        return graph.shortestPath(from: "A", to: "C", using: .bellmanFord(weight: .value))
    }
    return graph.shortestPath(from: "A", to: "C", using: .dijkstra(weight: .nonnegative(.value)))
}

let regular = Fares(edges: [("A", "C", 4), ("A", "B", 5), ("B", "C", 1)])
let sale = Fares(edges: [("A", "C", 4), ("A", "B", 5), ("B", "C", -2)])
precondition(route(in: regular, allowsRebates: false)?.vertices == ["A", "C"])
precondition(route(in: sale, allowsRebates: true)?.vertices == ["A", "B", "C"])
```

### Choose by the work you need

For a spanning tree, Kruskal considers edges in weight order. Prim grows
a tree from a vertex. Branch at the operation when the caller can request
a specific component or a tree spanning the entire graph.

```swift
import Graphs

let network = WeightedGraph<Int, Int>(edges: [(0, 1, 3), (2, 3, 5)])
func treeWeight(in network: WeightedGraph<Int, Int>, startingAt depot: Int?) -> Int? {
    if let depot {
        return network.minimumSpanningTree(using: .prim(weight: .value).startingAt(depot))?.totalWeight
    }
    return network.minimumSpanningTree(using: .kruskal(weight: .value))?.totalWeight
}
precondition(treeWeight(in: network, startingAt: 0) == 3 && treeWeight(in: network, startingAt: nil) == nil)
```

## Advanced: Parameterized Algorithms

### Cost Definitions

Use `.value` to read a stored edge value and `.uniform(1)` to count edges.
Use `.property` to read a property you define. A ``CostDefinition`` can
also combine several inputs. Here every transfer adds two minutes to
the time on the train. Boarding at home takes no extra time.

```swift
import Graphs

enum Minutes: EdgeProperty {
    static let defaultValue: UInt = 1
}

var trains = AdjacencyList()
let home = trains.addVertex()
let park = trains.addVertex()
let work = trains.addVertex()
trains.addEdge(from: home, to: park) { $0[Minutes.self] = 3 }
trains.addEdge(from: park, to: work)

let ride = trains.shortestDistance(from: home, to: work, weight: .property(Minutes.self))
let travel = CostDefinition<AdjacencyList, UInt> { edge, graph in
    graph[edge][Minutes.self] + (graph.source(of: edge) == home ? 0 : 2)
}
precondition(ride == 4 && trains.shortestDistance(from: home, to: work, weight: travel) == 6)
```

See <doc:PropertiesAndPropertyMaps> for key paths and caller-owned costs.

### Heuristic Functions

A ``Heuristic`` estimates the cost left to reach the goal. On a four-neighbor
grid with unit costs, Manhattan distance is a lower bound. The wall in
the middle forces a detour of two extra steps.

```swift
import Graphs

let grid = GridGraph.cells(in: ["S#E", "..."]) { $0 != "#" }
let start = GridGraph.Vertex(x: 0, y: 0)
let goal = GridGraph.Vertex(x: 2, y: 0)
let path = grid.shortestPath(
    from: start, to: goal,
    using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
)
precondition(path?.edges.count == 4)
```

Use `.euclideanDistance(to:)` for straight-line distance on a grid.
For coordinates stored in a SIMD vertex property, pass its key path with
`of:`. Keep the estimate in the same units as the edge costs.

## Observation Integration

Attach a handler to the chosen strategy. Its `Event` type determines the
available selectors. Here the direct link to C costs more than the trip via B.

```swift
import Graphs

let roads = WeightedGraph<String, UInt>(edges: [("A", "C", 8), ("A", "B", 1), ("B", "C", 2)])
var examined: [String] = []
let path = roads.shortestPath(
    from: "A", to: "C",
    using: .dijkstra(weight: .value).observing(.vertexExamined) { examined.append($0) }
)
precondition(examined == ["A", "B", "C"] && path?.vertices == examined)
```

See <doc:ObservingAlgorithms> for details.

## Design Guidelines

Start with the call you want clients to write. A concrete function is
enough when callers have no decision to make. For a configurable step
inside a strategy, consider a closure or an existing strategy family.
Introduce a protocol when callers need to supply their own implementation
of an operation.

- Require only the graph capabilities the operation needs. A search from a single vertex can often use ``IncidenceGraph`` without listing every vertex.
- Let the graph supply its descriptors. Use associated types for choices that belong to the strategy, such as the event type.
- Keep setup and cleanup inside the implementation. Pass observations through the operation so clients can inspect a run without changing it.

See <doc:AddingAnAlgorithm> for a complete protocol, implementation and factory.

## Real-World Example: Custom Search

A ``SearchAlgorithm`` returns a sequence, so the caller decides how far the search goes. This one takes a closure that ranks the vertices. Run `swift run CustomSearch` to try it.

@Snippet(path: "Graphs/Snippets/CustomSearch")

The search keeps its state inside the closure passed to `AnySequence`. State created outside of it would be used up by the first loop, and a second loop would find nothing.

## Next Steps

Now that you understand algorithm interfaces:

- Learn about <doc:ObservingAlgorithms> - Observing algorithm execution
- Explore <doc:PluggableArchitecture> - Component composition
- Study specific algorithms in the algorithm documentation

## See Also

- <doc:ObservingAlgorithms>
- <doc:PluggableArchitecture>
- <doc:Architecture>
- ``ShortestPathAlgorithm``
- ``TraversalAlgorithm``
- ``SearchAlgorithm``
