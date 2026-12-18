# Adding an Algorithm

Define a new graph algorithm that composes with every graph type in the library.

## Overview

Algorithms in Swift Graphs live **outside** graph types (strategy pattern): a graph instance does not know which shortest-path algorithm it can run, and an algorithm does not care which concrete graph type it operates on. The two meet through a protocol like ``ShortestPathAlgorithm`` whose `associatedtype Graph` constrains the graph capabilities the algorithm needs.

This indirection is what lets a single ``Dijkstra`` implementation work on ``AdjacencyList``, ``AdjacencyMatrix``, ``GridGraph``, lazy graphs, filtered views, and any user-defined graph that conforms to ``IncidenceGraph``.

Adding a new algorithm is a four-step recipe.

## Step 1 — Define the algorithm struct

Pick the protocol for the operation, such as ``ShortestPathAlgorithm`` or ``TraversalAlgorithm``. Constrain `Graph` to the capabilities the algorithm uses, such as ``IncidenceGraph`` for outgoing edges or ``VertexListGraph`` for enumerating all vertices. Put requirements like `Hashable` on the strategy, overload, or storage type that needs them.

```swift
public struct MyShortestPath<
    Graph: IncidenceGraph,
    Weight: AdditiveArithmetic & Comparable
>: ShortestPathAlgorithm where
    Graph.VertexDescriptor: Hashable
{
    public enum Event {
        case vertexExamined(Graph.VertexDescriptor)
        case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Weight>)
    }

    @usableFromInline let weight: CostDefinition<Graph, Weight>

    @inlinable
    public init(weight: CostDefinition<Graph, Weight>) {
        self.weight = weight
    }
}
```

Use ``CostDefinition`` for edge weights instead of taking a raw `KeyPath` or closure — that gives callers `.property(\.weight)`, `.uniform(1)`, or a fully custom closure for free.

An algorithm that is only correct without negative weights takes an `EdgeWeight: NonnegativeWeight` instead, declares `typealias Weight = EdgeWeight.Distance`, and reads `weight.costToExplore(edge, graph).distance`. Callers then cannot pass an `Int` or `Double` weight unless they mark it. See ``NonnegativeWeight``.

## Step 2 — Implement the algorithm's logic

Provide the protocol's required method(s), publishing typed events at the state transitions an observer would care about:

```swift
extension MyShortestPath {
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        observation?.receive(.vertexExamined(source))
        fatalError("Implement shortest-path search here")
    }
}
```

If your result reuses standard sentinels (a per-vertex distance, a predecessor edge per vertex), prefer the shared ``DistanceProperty`` and ``PredecessorEdgeProperty`` rather than declaring private property enums per algorithm.

If your strategy returns a single-source result with distances and predecessor edges, conform that result to ``ShortestPathResult`` to share path reconstruction.

## Step 3 — Add a static factory on the algorithm protocol

This is what makes the call site read naturally. Add a constrained extension on the algorithm protocol so the algorithm shows up as a `.myShortestPath(...)` member:

```swift
extension ShortestPathAlgorithm {
    public static func myShortestPath<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(
        weight: CostDefinition<G, W>
    ) -> Self where Self == MyShortestPath<G, W>, G.VertexDescriptor: Hashable {
        .init(weight: weight)
    }
}
```

If the strategy also conforms to ``ShortestPathUntilAlgorithm``, the same
factory works for a goal predicate. The refinement inherits the factory from
``ShortestPathAlgorithm``. Check both call sites before adding another overload.

If two independent protocols use the same strategy, a generic client can
require both. Defining the same factory on each protocol makes the call
ambiguous. Share a declaration through the narrowest factory protocol that
covers the operations. For example, ``SettledSearchFactories`` supplies
`.dijkstra(weight:)` to search, path and distance queries. Spanning tree
queries suggest `.prim(weight:)`, `.kruskal(weight:)` and `.boruvka(weight:)`.
Putting a factory on ``AlgorithmObserving`` would suggest it in both lists.

Check the result type of a modifier chain before combining factories.
In `.dijkstra(weight: .value).allPairs()`, the caller needs a
``RepeatedSingleSource`` strategy. The factory on
``ShortestPathsForAllPairsAlgorithm`` supplies the starting search for that chain.

## Step 4 — Use it

The algorithm now works with every graph type that satisfies its constraints:

```swift
let path = graph.shortestPath(
    from: a,
    to: b,
    using: .myShortestPath(weight: .uniform(1))
)
```

A graph can also invoke a client strategy with a vertex descriptor that has no equality or hashing conformance. For example, a one-hop traversal can collect outgoing edges and their destinations directly. Both calls below return the same stops.

```swift
struct Stop { let id: Int }
let stops = LazyIncidenceGraph { (stop: Stop) in stop.id == 0 ? [Stop(id: 1)] : [] }
let start = Stop(id: 0)
let direct = FirstHop().traverse(from: start, in: stops)
let forwarded = stops.traverse(from: start, using: FirstHop())
```

The explicit traversal and path overloads use the supplied strategy’s constraints. The default depth-first traversal needs hashable vertices to track visits.

### Check the graph operation with a generic client

When a graph method only calls the supplied strategy, the strategy protocol
should be enough to invoke it. This example works with any connectivity
strategy, including one that supplies its own finite vertex domain.

```swift
func connected<A: ConnectedPropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
    graph.isConnected(using: strategy)
}
```

The built-in `.dfs()` and `.bfs()` strategies need a vertex list to account
for every component. Keep that requirement on their factories and on
`isConnected()`. A client strategy working with an outgoing row generator
must account for every vertex itself, including isolates.

### Support long paths

Keep a search's path in an array instead of calling a function once per vertex. A task can run on a thread with a 512 KB stack, which a recursive search overflows on a path of a few hundred vertices. Add the algorithm to `DeepGraphTests`, which runs on a stack of that size.

### Support cancellation

`withTaskCancellation` stops an algorithm by ending the vertex and edge sequences it reads, possibly between any two elements. An algorithm that reads the graph as it goes needs no extra code. List the vertices once and keep them, because a second listing can be shorter. An algorithm that copies the graph first checks `graph.hasRunOut` between rounds and returns what it has. Add the algorithm to the list in `CancellationTests`, which cancels it at every point.

Add tests under `Tests/GraphsTests/Algorithms/` using Swift Testing (`@Test` / `#expect`), and your algorithm is done.

## Topics

### Related

- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>
- <doc:PluggableArchitecture>
- <doc:PropertiesAndPropertyMaps>
