# Adding an Algorithm

Give callers a new strategy for an existing graph operation.

## Start with the call

A train ride from Home to Office costs 9 directly and 7 via Market.
A passenger might ask for the cheapest route to Office or the cheapest
ride to any other stop. A single strategy can answer both questions.

```swift
let route = trains.shortestPath(from: "Home", to: "Office", using: .scanningDijkstra(weight: .value))
let nearest = trains.shortestPath(from: "Home", until: { $0 != "Home" }, using: .scanningDijkstra(weight: .value))
```

The graph already knows how to ask both questions. Add the choice to
`using:` so that callers can discover it while choosing a path strategy.

## Choose a protocol

For a fixed destination, implement ``ShortestPathAlgorithm``. If the search
can also stop at the cheapest vertex matching a predicate, implement
``ShortestPathUntilAlgorithm``. It inherits the first protocol and supplies
the fixed-destination operation when vertices support equality.

The example below scans the unsettled vertices for the smallest distance.
It needs only outgoing edges, so its graph can be any ``IncidenceGraph``,
including a ``LazyIncidenceGraph``. Its dictionaries and set need hashable
vertices. Put that requirement on the strategy.

Run `swift run CustomAlgorithm` from the package root to see the route,
the nearest stop and the order in which the search examines stops.

@Snippet(path: "Graphs/Snippets/CustomAlgorithm")

## Implement the search

Check the goal when removing the cheapest vertex from `open`. The search
discovers Office at 9 before it discovers the cheaper connection through
Market. Stopping at discovery would return the more expensive ride.

Use ``CostDefinition`` so the caller can choose `.value`, `.uniform(1)`,
a named property or a custom reader. Dijkstra requires a
``NonnegativeWeight``. This example accumulates fixed-width integer
distances and skips any candidate that overflows. Adding another
nonnegative cost cannot make that candidate fit again.

Publish an event when the search examines a vertex. The supplied
``AlgorithmObservation`` receives the same events for either kind of
goal. Use `Never` for a strategy without events. When publishing an event
enum, leave room for new cases with `@nonexhaustive` inside
`#if hasAttribute(nonexhaustive)`.

If a strategy stores distances or predecessor edges in vertex properties,
use ``DistanceProperty`` or ``PredecessorEdgeProperty``. For a saved
single-source result, conform to ``ShortestPathResult`` to share path
reconstruction.

## Offer one factory

The static factory on ``ShortestPathAlgorithm`` returns `Self` and
constrains it to `ScanningDijkstra<G, W>`. Swift infers the graph from
the query and the weight from the reader. Both `to:` and `until:` can
use that factory. A caller can also save the concrete strategy and
attach an observer for one call.

When contributing a strategy to the library, make the strategy, its
initializer, the protocol witnesses and the factory public. Use the same
feature guard as the other strategies in the family. Try the factory in
both call sites before adding an overload.

## Check the graph requirements

A one-hop traversal can collect the source and its neighbors without
comparing vertices. Both calls below work even though `Stop` has no
equality or hashing conformance.

```swift
import Graphs

struct Stop { let id: Int }

struct FirstHop<G: IncidenceGraph>: TraversalAlgorithm {
    typealias Graph = G
    typealias Event = Never

    func traverse(
        from source: G.VertexDescriptor,
        in graph: G,
        observation: AlgorithmObservation<Never>?
    ) -> TraversalResult<G.VertexDescriptor, G.EdgeDescriptor> {
        let edges = Array(graph.outgoingEdges(of: source))
        return .init(vertices: [source] + edges.compactMap(graph.destination(of:)), edges: edges)
    }
}

let stops = LazyIncidenceGraph { (stop: Stop) in stop.id == 0 ? [Stop(id: 1)] : [] }
let start = Stop(id: 0)
let direct = FirstHop().traverse(from: start, in: stops)
let forwarded = stops.traverse(from: start, using: FirstHop())
precondition(direct.vertices.map(\.id) == [0, 1])
precondition(forwarded.vertices.map(\.id) == [0, 1])
```

The explicit traversal and path overloads use the supplied strategy’s constraints. The default depth-first traversal needs hashable vertices to track visits.

### Check the graph operation with a generic client

When a graph method only calls the supplied strategy, the strategy protocol
should be enough to invoke it. This example works with any connectivity
strategy, including one that supplies its own finite vertex domain.

```swift
import Graphs

func connected<A: ConnectedPropertyAlgorithm>(_ graph: A.Graph, using strategy: A) -> Bool {
    graph.isConnected(using: strategy)
}
```

The built-in `.dfs()` and `.bfs()` strategies need a vertex list to account
for every component. Keep that requirement on their factories and on
`isConnected()`. A client strategy working with an outgoing row generator
must account for every vertex itself, including isolates.

## Test a library contribution

### Support long paths

Keep a search's path in an array instead of calling a function once per vertex. A task can run on a thread with a 512 KB stack, which a recursive search overflows on a path of a few hundred vertices. Add the algorithm to `DeepGraphTests`, which runs on a stack of that size.

### Keep sums exact

An algorithm that adds up weights follows the rules in <doc:NumbersAndOverflow>. For signed paths, compare candidates with the library’s internal `RelaxationDistance` values, which stay exact when an integer type overflows, and convert only the answer. Add the algorithm to `NarrowWeightProperties`, which compares its answers for `UInt8` and `UInt` weights.

### Support cancellation

`withTaskCancellation` stops an algorithm by ending the vertex and edge sequences it reads, possibly between any two elements. An algorithm that reads the graph as it goes needs no extra code. List the vertices once and keep them, because a second listing can be shorter. An algorithm that copies the graph first checks `graph.hasRunOut` between rounds and returns what it has. Add the algorithm to the list in `CancellationTests`, which cancels it at every point.

Add tests under `Tests/GraphsTests/Algorithms/` using Swift Testing (`@Test` / `#expect`), and your algorithm is done.

## Topics

### Related

- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>
- <doc:PluggableArchitecture>
- <doc:PropertiesAndPropertyMaps>
