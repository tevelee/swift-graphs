# Algorithm Interfaces

Learn how algorithm protocols enable the strategy pattern and how to create custom algorithms.

## Overview

Swift Graphs defines **algorithm families as protocols**. This design allows multiple implementations of the same algorithm type, selected at the call site. You can use built-in algorithms or create your own that work seamlessly with all compatible graphs.

## Choose a strategy at the call site

Start with the graph operation. For example, `graph.shortestPath(from: start, to: goal)` finds the fewest edges. If a nonnegative edge cost is all you need to supply, use `weight:`. The following calls find the same route.

```swift
let trains = WeightedGraph<String, UInt> { ("Center", "Airport", 45) }
let route = trains.shortestPath(from: "Center", to: "Airport", weight: .value)
let explicit = trains.shortestPath(from: "Center", to: "Airport", using: .dijkstra(weight: .value))
```

Use `using:` when you need a specific strategy, configuration or observer. Swift infers the graph and compatible strategy family from the operation. For example, `.dijkstra(weight:)` saves a predecessor tree in `shortestPaths` and produces lazy visits in `search`. Chain modifiers on the strategy before passing it in. See <doc:ObservingAlgorithms> for examples.

Uniform-cost search also shares its result, event, event selectors and priority item types with Dijkstra.

Chaining `filterVertices` and `filterEdges` now infers a single view. Use `.base` to access the original graph and call `costFromBase` once. To keep an intermediate view, specify the nested result type explicitly, for example `FilteredGraphView<FilteredGraphView<Roads>>`.

## Customize a decision inside a strategy

A greedy coloring gives each vertex the first color its neighbors have left free. Changing the order can change how many colors you use. Run `swift run --traits Analysis StrategyChoices` to compare two orders on the chain A → B → C → D.

@Snippet(path: "Graphs/Snippets/StrategyChoices")

The priority closure puts A and D first. They share a color. B needs a second color, and C now sees both colors on its neighbors. The degree ordering starts with B and C, so the two endpoints can reuse those two colors.

Use `ordered(by:)` when you already have a rule for comparing two vertices. Use `ordered(using:)` when the graph determines the order. The latter accepts the same strategies as `orderVertices(using:)`.

The tree check combines two independent choices. The graph supplies the vertex and edge types, and each argument to `.composite` selects its own algorithm family. Try changing just `cyclicAlgorithm:` to `.dfs()`. The check still uses BFS for connectivity. The tree check alone is available in core.

### Choose a modifier by the decision it changes

| Decision | Example | Trait |
| --- | --- | --- |
| Which ready task runs next? | `.kahn().prioritizing(by: <)` | Connectivity |
| Which Hamiltonian successor should be tried first? | `.backtracking().orderingCandidates(by: .degreeBased)` | Advanced |
| Which groups are large enough and include a member? | `.bronKerbosch().minimumSize(4).containing(member)` | Advanced |
| Which neighbors contribute to refinement? | `.weisfeilerLehman().includingIncomingEdges()` | Advanced |
| Which vertices receive restart probability? | `.pageRank().personalized(by: weights)` | Analysis |
| Which distances determine centrality? | `.harmonic(using: .bfs())` | Analysis |

| Which paths contribute to betweenness? | `.betweenness(using: .bfs().recordingAllPredecessors())` | Analysis |
| Which links carry more influence? | `.pageRank().weighted(by: .edge { clicks[$0] })` | Analysis |
| Which vertices move first? | `.louvain().ordered(using: .sorted(by: precedes))` | Analysis |
| Which vertex wins a saturation and degree tie? | `.dsatur().breakingTies(by: precedes)` | Analysis |
| Which equal-cost edge comes first? | `.prim(weight: cost).breakingTies(by: preferred)` | Optimization |
| Which labels must a mapping preserve? | `.vf2().matchingVertices(sameKind).matchingEdges(sameLabel)` | Advanced |
| Which directed links count toward a clique? | `.bronKerbosch().requiringReciprocalEdges()` | Advanced |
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
let trains = InlineGraph(edges: [("Depot", "Junction"), ("Junction", "Terminal")])
let fare = trains.shortestDistance(from: "Depot", to: "Terminal", weight: .nonnegative(.uniform(3)))
// fare == 6

let nearest = trains.shortestDistance(
    from: "Depot", until: { $0 == "Junction" || $0 == "Terminal" },
    using: .dijkstra(weight: .nonnegative(.uniform(3)))
)
// nearest == 3
```

### Choosing how much search to retain

Use `shortestDistance` for one cost and `shortestDistances` for a map of costs. Use `shortestPath` for one route and `shortestPaths` to save a predecessor tree. For a stream of destinations, `search(from:using:).settledPaths()` resumes one BFS, Dijkstra or uniform-cost search. See <doc:ReusingResults> for a worked example and cache invalidation rules.

### Adapting a strategy you already have

Use the native `.bfs()` or `.dijkstra(weight:)` strategy in a distance query to avoid building a predecessor tree. If your strategy only implements ``SingleSourceShortestPathAlgorithm``, `distancesOnly()` copies its finite labels into the requested storage. Use `allPairs()` to run that strategy once per listed vertex, retaining every row. This can take quadratic space.

```swift
let routes = InlineGraph(edges: [(0, 1), (1, 2)])
let strategy = BellmanFordShortestPath<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
let costs = routes.shortestDistances(from: 0, using: strategy.distancesOnly())
let table = routes.shortestPathsForAllPairs(using: strategy.allPairs())
precondition(costs[2] == -2 && table.distance(from: 0, to: 2) == .finite(-2))
```

A negative cycle leaves the distance projection empty or invalidates the entire repeated table. If you need to diagnose a cycle, keep the single-source result and check `hasNegativeCycle`. You can pass a configured BFS directly to each operation. Each call starts a fresh search with the same rules.

```swift
let local = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().withinHops(1)
let stops = routes.traverse(from: 0, using: local).vertices  // [0, 1]
let nearby = routes.shortestPaths(from: 0, using: local)
let connections = routes.shortestPathsForAllPairs(using: local.allPairs())
```

Use `kShortestPaths(from:to:k:using:)` with Yen for ranked alternatives. Bellman–Ford and SPFA build a single-source tree. Johnson and Floyd–Warshall compute the whole table, so keep that table when you need several routes.

### Traversal Algorithms

``TraversalAlgorithm`` collects vertices and edges in a ``TraversalResult``. Use `.bfs()` for level order or `.dfs(order:)` for a particular depth-first order.

```swift
let result = graph.traverse(from: start, using: .dfs(order: .preorder))
```

Use `traversal()` to collect the vertices and edges a search examines, in event order. For weighted searches, `traversal(edges: .relaxed)` collects every improvement. Two edges to the same vertex can both appear if the second one improves the first offer.

```swift
let result = trains.traverse(from: "Center", using: .dijkstra(weight: .value).traversal(edges: .relaxed))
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

``SearchAlgorithm`` produces a lazy sequence. For example, `.bfs()` selects ``BFSSearch``, which returns a ``BreadthFirstSearch`` sequence. Inspect each visit and stop when you have enough information.

```swift
// Process results lazily
for visit in graph.search(from: start, using: .bfs()) {
    if visit.currentVertex == target {
        break  // Early termination
    }
}
```

### Share a strategy between search and traversal

A configured BFS or DFS can supply both operations. Each call starts a fresh search with the same limits and traversal rules. For example, a dependency viewer can stop at the first finished module or collect the complete build order on an acyclic dependency graph.

```swift
let modules = InlineGraph(edges: [("App", "UI"), ("UI", "Core")])
let order = DFSOrderedSearch<InlineGraph<String, SimpleEdge<String>>>(order: .postorder)
let first = modules.search(from: "App", using: order).prefix(1)  // Core
let all = modules.traverse(from: "App", using: order).vertices   // Core, UI, App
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

Use ``ColoringAlgorithm`` with the Analysis trait. Start with `colorGraph()` for greedy coloring. Choose `.greedy().ordered(by:)` or `.greedy().ordered(using:)` to change the vertex order. The `.sequential(orderUsing:)` factory accepts the same ordering strategies. For a saturation-based choice use `.dsatur()`, and for Welsh–Powell use `.welshPowell()`.

```swift
let coloring = graph.colorGraph(using: .dsatur())
print("Colors used", coloring.colorCount)
```

Use `colorGraph(storingIn:using:)` to write the assigned colors into a vertex map and receive a ``ColoringSummary`` with the color count and validity.

### Connected Components Algorithms

```swift
protocol ConnectedComponentsAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph & VertexListGraph
    associatedtype Event
    
    func connectedComponents(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ConnectedComponentsResult<Graph.VertexDescriptor>
}
```

**Implementations:**
- `DFSConnectedComponentsAlgorithm` - DFS-based, O(V + E)
- `UnionFindConnectedComponentsAlgorithm` - Union-Find, O(E α(V))

**Usage:**

```swift
let components = graph.connectedComponents(using: .unionFind())
```

### Articulation Points Algorithms

```swift
protocol ArticulationPointsAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Event

    func articulationPoints(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>
}
```

**Implementations:**
- `TarjanArticulationPointsAlgorithm` - Single DFS pass, O(V + E)

**Usage:**

```swift
let result = graph.articulationPoints(using: .tarjan())
print("Cut vertices: \(result.cutVertices)")
print("Bridges: \(result.bridges)")
```

### Minimum Spanning Tree Algorithms

With Optimization, choose a ``MinimumSpanningTree`` when you need one
connected component. Choose a ``MinimumSpanningForest`` to keep every
component, including isolates. Both expose the selected links as a graph.

```swift
let forest = network.minimumSpanningForest(weight: cost)
let local = network.minimumSpanningTree(using: .prim(weight: cost).startingAt(depot))
let merged = network.minimumSpanningForest(using: .boruvka(weight: cost))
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

Both forms of Prim and Kruskal conform to ``SpanningTreeEdgesAlgorithm``.
Use `spanningTreeEdges(using:)` to consume one accepted edge at a time.

### Minimum Cut Algorithms

```swift
protocol MinimumCutAlgorithm<Graph, Weight>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph & VertexListGraph
    associatedtype Weight: Numeric & Comparable
    associatedtype Event

    func minimumCut(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MinimumCutResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>?
}
```

**Implementations:**
- `StoerWagner` - Maximum adjacency ordering, O(V³)

**Usage:**

```swift
let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))
print("Cut weight: \(result?.cutWeight)")
print("Partition A: \(result?.partitionA)")
print("Partition B: \(result?.partitionB)")
```

## Creating Custom Algorithms

### Step 1: Define Algorithm Type

Conform to appropriate protocol:

```swift
/// Custom bidirectional Dijkstra
struct BidirectionalDijkstra<G: BidirectionalGraph, W: NonnegativeWeight>:
    ShortestPathAlgorithm
{
    typealias Graph = G
    typealias Weight = W.Distance
    enum Event {
        case vertexExamined(G.VertexDescriptor)
    }
    
    let weight: CostDefinition<G, W>
    
    init(weight: CostDefinition<G, W>) {
        self.weight = weight
    }
}
```

### Step 2: Implement Required Methods

```swift
extension BidirectionalDijkstra {
    func shortestPath(
        from source: G.VertexDescriptor,
        to destination: G.VertexDescriptor,
        in graph: G,
        observation: AlgorithmObservation<Event>?
    ) -> Path<G.VertexDescriptor, G.EdgeDescriptor>? {
        // Search from both source and destination simultaneously
        var forwardDist: [G.VertexDescriptor: Weight] = [source: .zero]
        var backwardDist: [G.VertexDescriptor: Weight] = [destination: .zero]
        
        var forwardQueue = PriorityQueue<(G.VertexDescriptor, Weight)>()
        var backwardQueue = PriorityQueue<(G.VertexDescriptor, Weight)>()
        
        forwardQueue.push((source, .zero))
        backwardQueue.push((destination, .zero))
        
        var bestPath: Weight? = nil
        var meetingVertex: G.VertexDescriptor? = nil
        
        while !forwardQueue.isEmpty && !backwardQueue.isEmpty {
            // Forward search step
            if let (u, distU) = forwardQueue.pop() {
                observation?.receive(.vertexExamined(u))
                
                for edge in graph.outgoingEdges(of: u) {
                    guard let v = graph.destination(of: edge) else { continue }
                    let edgeWeight = weight.costToExplore(edge, graph).distance
                    let newDist = distU + edgeWeight
                    
                    if forwardDist[v] == nil || newDist < forwardDist[v]! {
                        forwardDist[v] = newDist
                        forwardQueue.push((v, newDist))
                        
                        // Check if paths meet
                        if let backDist = backwardDist[v] {
                            let totalDist = newDist + backDist
                            if bestPath == nil || totalDist < bestPath! {
                                bestPath = totalDist
                                meetingVertex = v
                            }
                        }
                    }
                }
            }
            
            // Backward search step (symmetric)
            // ... similar code for backward direction ...
        }
        
        // Reconstruct path if found
        if let meeting = meetingVertex {
            return reconstructPath(forward: forwardDist, backward: backwardDist, meeting: meeting)
        }
        
        return nil
    }
}
```

### Step 3: Add Convenience Factory

```swift
extension ShortestPathAlgorithm where Self == BidirectionalDijkstra<some BidirectionalGraph, some NonnegativeWeight> {
    static func bidirectionalDijkstra<G: BidirectionalGraph, W: NonnegativeWeight>(
        weight: CostDefinition<G, W>
    ) -> BidirectionalDijkstra<G, W> {
        BidirectionalDijkstra(weight: weight)
    }
}
```

### Step 4: Use It

```swift
// Works with any bidirectional graph!
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: .bidirectionalDijkstra(weight: .nonnegative(.property(\.weight)))
)
```

## Algorithm Selection Strategies

Each strategy has its own type, so a function cannot return one or the other as `some ShortestPathAlgorithm`. Choose around the call instead.

### Based on Graph Properties

```swift
func route(in graph: AdjacencyList, from start: Vertex, to goal: Vertex, hasNegativeWeights: Bool) -> Route? {
    if hasNegativeWeights {
        graph.shortestPath(from: start, to: goal, using: .bellmanFord(weight: .property(\.weight)))
    } else {
        graph.shortestPath(from: start, to: goal, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
    }
}

typealias Vertex = AdjacencyList.VertexDescriptor
typealias Route = Path<Vertex, AdjacencyList.EdgeDescriptor>
```

### Based on Performance Requirements

```swift
let isSparse = graph.edgeCount < graph.vertexCount * graph.vertexCount / 4
let tree = isSparse
    ? graph.minimumSpanningTree(using: .kruskal(weight: .property(\.weight)))
    : graph.minimumSpanningTree(using: .prim(weight: .property(\.weight)))
```

## Advanced: Parameterized Algorithms

### Cost Definitions

Algorithms that need edge weights use `CostDefinition`:

```swift
struct CostDefinition<Graph: Graphs.Graph, Cost> {
    let costToExplore: (Graph.EdgeDescriptor, Graph) -> Cost
}
```

**Built-in factories:**

```swift
// Extract from properties
.property(\.weight)

// Uniform cost
.uniform(1.0)

// Custom computation
.init { edge, graph in
    let distance = graph[edge].weight
    let traffic = graph[edge].traffic
    return distance * traffic  // Consider traffic
}
```

### Heuristic Functions

A* and best-first search use heuristics:

```swift
struct Heuristic<Graph: Graphs.Graph, EstimatedCost> {
    let estimatedCost: (Graph.VertexDescriptor, Graph) -> EstimatedCost
}
```

**Built-in heuristics for spatial graphs:**

```swift
// A four-neighbor grid with unit edge costs
.manhattanDistance(to: goal)

// Straight-line distance between grid cells, as a Double
.euclideanDistance(to: goal)

// Coordinates stored in a SIMD vertex property of your own
.euclideanDistance(to: goal, of: \.coordinate)
.manhattanDistance(to: goal, of: \.coordinate)

// A custom lower bound
.init { vertex, _ in minimumTravelTime[vertex] ?? 0 }
```

## Observation Integration

Algorithm protocols publish an `Event` associated type and accept a typed observation. Attach the handler to the chosen strategy.

```swift
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: .dijkstra(weight: .nonnegative(.property(\.weight)))
        .observing(.vertexExamined) { print("Examining \($0)") }
)
```

See <doc:ObservingAlgorithms> for details.

## Design Guidelines

### When to Create a Protocol

Create an algorithm protocol when:

1. **Multiple implementations exist** - DFS, BFS, etc.
2. **Trade-offs differ** - Kruskal vs. Prim
3. **Users might extend** - Custom search strategies

### When to Use Concrete Types

Use concrete types when:

1. **Only one implementation** - Unique algorithm
2. **No extensibility needed** - Internal helper
3. **Performance critical** - Avoid indirection

### Protocol Design Best Practices

1. **Minimal requirements** - Only essential methods
2. **Associated types** - Allow implementation flexibility
3. **Typed observation** - Enable passive instrumentation
4. **Generic constraints** - Specify graph requirements

```swift
// ✅ Good: Minimal, flexible
protocol MyAlgorithm<Graph> {
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    func run(in graph: Graph) -> Result
}

// ❌ Bad: Too many requirements
protocol MyAlgorithm {
    func run(in graph: AdjacencyList) -> Result  // Hardcoded type
    func preprocess()  // Unnecessary
    func postprocess()  // Unnecessary
}
```

## Real-World Example: Custom Search

Let's implement a custom best-first search with custom priority:

```swift
/// Best-first search with custom priority function
struct CustomBestFirstSearch<G: IncidenceGraph>: SearchAlgorithm
where G.VertexDescriptor: Hashable
{
    typealias Graph = G
    typealias SearchSequence = AnySequence<G.VertexDescriptor>
    enum Event {
        case vertexExamined(G.VertexDescriptor)
        case vertexDiscovered(G.VertexDescriptor)
    }
    
    let priority: (G.VertexDescriptor, G) -> Double
    
    func search(
        from source: G.VertexDescriptor,
        in graph: G,
        observation: AlgorithmObservation<Event>?
    ) -> SearchSequence {
        var visited: Set<G.VertexDescriptor> = []
        var queue = PriorityQueue<(G.VertexDescriptor, Double)>()
        
        queue.push((source, priority(source, graph)))
        visited.insert(source)
        
        return AnySequence {
            AnyIterator {
                guard let (vertex, _) = queue.pop() else { return nil }
                
                observation?.receive(.vertexExamined(vertex))
                
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let neighbor = graph.destination(of: edge) else { continue }
                    
                    if !visited.contains(neighbor) {
                        visited.insert(neighbor)
                        let pri = self.priority(neighbor, graph)
                        queue.push((neighbor, pri))
                        observation?.receive(.vertexDiscovered(neighbor))
                    }
                }
                
                return vertex
            }
        }
    }
}

// Use it
for vertex in graph.search(from: start, using: CustomBestFirstSearch { vertex, graph in
    // Prioritize by degree (visit high-degree vertices first)
    -Double(graph.outDegree(of: vertex))
}) {
    print("Visited: \(vertex)")
}
```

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
