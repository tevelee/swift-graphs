# Algorithm Interfaces

Learn how algorithm protocols enable the strategy pattern and how to create custom algorithms.

## Overview

Swift Graphs defines **algorithm families as protocols**. This design allows multiple implementations of the same algorithm type, selected at the call site. You can use built-in algorithms or create your own that work seamlessly with all compatible graphs.

## Algorithm Protocol Pattern

### The Core Idea

Instead of hard-coding algorithms into graphs, Swift Graphs makes algorithms:

1. **External** - Algorithms are separate types
2. **Interchangeable** - Multiple implementations of same interface
3. **Selectable** - Choose at call site
4. **Generic** - Work with any compatible graph

```swift
// ❌ Old approach: Algorithm baked into graph
class Graph {
    func dijkstra() -> Path { ... }
    func aStar() -> Path { ... }
    // Graph knows about specific algorithms
}

// ✅ Swift Graphs: Algorithm as parameter
extension IncidenceGraph {
    func shortestPath(
        using algorithm: some ShortestPathAlgorithm  // Inject strategy
    ) -> Path? {
        algorithm.shortestPath(in: self)
    }
}
```

### Benefits

- **Flexibility** - Add new algorithms without modifying graphs
- **Testability** - Mock algorithms for testing
- **Choice** - Pick best algorithm for your use case
- **Extensibility** - Users can add custom algorithms

## Common Algorithm Families

Swift Graphs defines several algorithm protocol families:

### Shortest Path Algorithms

```swift
protocol ShortestPathAlgorithm<Graph, Weight>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Weight: AdditiveArithmetic & Comparable
    associatedtype Event
    
    func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}
```

**Implementations:**
- `Dijkstra` - Non-negative weights, O((V + E) log V)
- `AStar` - With heuristic, often faster than Dijkstra
- `BellmanFord` - Handles negative weights, O(V × E)
- `FloydWarshall` - All-pairs, O(V³)
- `Johnson` - All-pairs for sparse graphs

**Usage:**

```swift
// Choose at call site
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: .dijkstra(weight: .nonnegative(.property(\.weight)))
)
```

When only the cost is needed, use `shortestDistance`. Dijkstra stops at the first qualifying vertex it settles. A* also accepts a goal predicate when its heuristic estimates the distance to the nearest goal.

```swift
let trains = InlineGraph(edges: [("Depot", "Junction"), ("Junction", "Terminal")])
let fare = trains.shortestDistance(from: "Depot", to: "Terminal", using: .dijkstra(weight: .nonnegative(.uniform(3))))
// fare == 6

let nearest = trains.shortestDistance(
    from: "Depot", until: { $0 == "Junction" || $0 == "Terminal" },
    using: .dijkstra(weight: .nonnegative(.uniform(3)))
)
// nearest == 3
```

### Choosing how much search to retain

Use `shortestPath(from:to:)` for one destination. Use `shortestPaths(from:using:)` for a complete row when you expect to need most of the destinations. For a series of requests from one origin, `settledPaths()` advances one BFS or Dijkstra iterator only until the requested vertex has a final distance.

```swift
let roads = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
let routes = roads.search(from: 0, using: .bfs()).settledPaths()
precondition(routes.distance(to: 1) == 1)
precondition(!routes.hasReached(3))
precondition(routes.path(to: 3)?.vertices == [0, 1, 2, 3])
```

The index retains distances and predecessor edges for settled vertices. A query for an unreachable destination exhausts the search, which can run forever on an infinite graph. BFS and Dijkstra use the original graph to reconstruct each path. Keep the graph and costs stable and confine the index to one execution context.

Use `paths()` to read paths by destination. Each read reconstructs a path from the shared predecessor edges. Apply `memoized(capacity:)` to retain the vertex and edge arrays of frequently requested paths. A second map can retain independent searches by origin.

```swift
let trips = roads.vertexMap { origin in
    roads.search(from: origin, using: .bfs())
        .settledPaths().paths().memoized(capacity: 64)
}.memoized(capacity: 8)

let first = trips[0][1]
let farther = trips[0][3]  // Continues the search from 0.
let again = trips[0][1]    // Reuses the reconstructed path.
trips[0].invalidate(1)     // Keeps the settled distances and predecessors.
trips.invalidate(0)        // The next lookup from 0 starts a fresh search.
```

If shared costs or topology change, discard all affected searches. Clearing only the reconstructed paths leaves the old predecessor edges in place.

### Traversal Algorithms

```swift
protocol TraversalAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Event
    
    func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>
}
```

**Implementations:**
- `DepthFirstSearch` - DFS with preorder/postorder/inorder
- `BreadthFirstSearch` - BFS level-by-level
- `BestFirstSearch` - Priority-guided traversal

**Usage:**

```swift
let result = graph.traverse(from: start, using: .dfs(order: .preorder))
```

### Search Algorithms

```swift
protocol SearchAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype SearchSequence: Sequence
    associatedtype Event
    
    func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> SearchSequence
}
```

**Difference from Traversal:** Returns a **sequence** that can be iterated, allowing early termination.

**Implementations:**
- `DepthFirstSearch` - Also conforms to SearchAlgorithm
- `BreadthFirstSearch` - Also conforms to SearchAlgorithm
- `UniformCostSearch` - Cost-based exploration
- `IterativelyDeepeningDFS` - Memory-efficient depth search

**Usage:**

```swift
// Process results lazily
for vertex in graph.search(from: start, using: .bfs()) {
    if vertex == target {
        break  // Early termination
    }
}
```

### Coloring Algorithms

```swift
protocol ColoringAlgorithm<Graph, Color>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph & VertexListGraph
    associatedtype Color: Hashable & Equatable
    associatedtype Event
    
    func color(
        graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphColoring<Graph.VertexDescriptor, Color>
}
```

**Implementations:**
- `GreedyColoring` - Simple, fast
- `DSaturColoring` - Better quality, slower
- `WelshPowellColoring` - Degree-based ordering

**Usage:**

```swift
let coloring = graph.colorGraph(using: .dsatur())
print("Colors used: \(coloring.colorCount)")
```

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
- `DFSConnectedComponents` - DFS-based, O(V + E)
- `UnionFindConnectedComponents` - Union-Find, O(E α(V))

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

```swift
protocol MinimumSpanningTreeAlgorithm<Graph, Weight>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Weight: AdditiveArithmetic & Comparable
    associatedtype Event
    
    func minimumSpanningTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> SpanningTree<Graph.VertexDescriptor, Graph.EdgeDescriptor>
}
```

**Implementations:**
- `KruskalMST` - Edge-based, good for sparse graphs
- `PrimMST` - Vertex-based, good for dense graphs
- `BoruvkaMST` - Parallel-friendly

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

Algorithm protocols publish an `Event` associated type and accept a typed observation:

```swift
protocol ShortestPathAlgorithm: AlgorithmObserving {
    associatedtype Event
    
    func shortestPath(..., observation: AlgorithmObservation<Event>?) -> Path?
}
```

**Usage:**

```swift
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: DijkstraShortestPathAlgorithm<AdjacencyList, Nonnegative<Double>>(
        weight: .nonnegative(.property(\.weight))
    )
    .observing(.vertexExamined) {
        print("Examining \($0)")
    }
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
