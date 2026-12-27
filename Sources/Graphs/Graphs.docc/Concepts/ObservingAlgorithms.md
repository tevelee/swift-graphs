# Observing Algorithms

Observe graph algorithms through typed, synchronous event streams.

## Overview

Algorithms publish an algorithm-specific `Event` enum. Attach an observation to
an algorithm value before passing it to a graph operation:

```swift
var examinedVertices: [AdjacencyList.VertexDescriptor] = []

let path = graph.shortestPath(
    from: source,
    to: destination,
    using: .dijkstra(weight: .nonnegative(.property(\.weight)))
        .observing(.vertexExamined) { vertex in
            examinedVertices.append(vertex)
        }
        .observing(.edgeRelaxed) { relaxation in
            print(relaxation.edge, relaxation.newCost)
        }
)
```

The selected-event form delivers only the selected payload. Use the full event
stream when one handler needs several event kinds:

```swift
let algorithm = BreadthFirstSearch<AdjacencyList>()
    .observing { event in
        switch event {
            case .vertexDiscovered(let vertex):
                print("discovered", vertex)
            case .edgeExamined(let edge):
                print("examined", edge)
            default:
                break
        }
    }
```

A later release can add events, so always end the switch with `default`. Use
`@unknown default` instead when you handle every current case and want the compiler
to tell you about new ones. In the Swift 6 language mode, recent compilers require one
of the two.

### Forward events to another task

Observation runs synchronously. To process events in another task, yield them
to an `AsyncStream`. Built-in event enums are `Sendable` when the values in
their cases are `Sendable`. The graph and observer can stay in the calling task.

```swift
typealias Roads = WeightedGraph<Int, UInt>
let roads = Roads(edges: [(0, 1, 4), (0, 2, 1), (2, 1, 1)])
let (events, sink) = AsyncStream<Dijkstra<Roads, UInt>.Event>.makeStream()
let progress = Task {
    for await event in events {
        if case .vertexExamined(let vertex) = event { print(vertex) }
    }
}

let route = roads.shortestPath(
    from: 0, to: 1,
    using: .dijkstra().observing { event in sink.yield(event) }
)
sink.finish()
await progress.value
```

The stream buffers every event by default. If a display only needs the latest
event, pass `bufferingPolicy: .bufferingNewest(1)` to `makeStream`.

### Observe color assignments

With the Analysis trait, use `.colorAssigned` to update a display as each vertex receives a color.
The same handler works with greedy, sequential, DSatur and Welsh–Powell coloring.
A vertex left uncolored when a palette runs out produces no assignment.

```swift
let conflicts = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (1, 2, 1)])
let plan = conflicts.coloring(
    using: .dsatur().observing(.colorAssigned) { assignment in
        print(assignment.vertex, assignment.color)
    }
)
```

Breadth-first and depth-first bipartition checks also support `.colorAssigned`.
Color 1 marks the left partition and color 2 marks the right. A conflict can
still invalidate the partition after the algorithm has assigned colors.

```swift
let shifts = InlineGraph(edges: [("Ada", "early"), ("Ben", "early"), ("Ben", "late")])
let sides = shifts.bipartition(
    using: .bfs().observing(.colorAssigned) { print($0.vertex, $0.color) }
)
```

For a custom strategy, conform its event type to ``ColorAssignedEvent`` and return
the vertex and color from `colorAssignment(from:)`. Return `nil` for other events.

## Choose the operation before configuring it

- Use `traverse(from:)` to collect the visited vertices and edges. Use `search(from:)` for a lazy sequence of visits. Both default to depth-first order.
- Use `shortestPath(from:to:)` for a route. It defaults to breadth-first search. Add `weight:` for Dijkstra or `using:` to pick and observe a strategy.
- Use a graph view when every operation should see the same restriction. Use `.excluding([closed])` or `.allowing { from, to in … }` to restrict one strategy. An observer records events without deciding which steps to take.

## Composition

Attach multiple observations by chaining `observing`. Handlers run
synchronously in attachment order before the algorithm continues:

```swift
let algorithm = BreadthFirstSearch<AdjacencyList>()
    .observing { metrics.record($0) }
    .observing { logger.log($0) }
```

If multiple runs share the same event type, name the handler once. Applying an observation to a strategy preserves the handler across executions. Each execution gets fresh search state.

```swift
let metrics = AlgorithmObservation<BreadthFirstSearch<AdjacencyList>.Event> { event in
    print(event)
}
let visits = graph.search(from: source, using: .bfs().observing(metrics))
```

### Name the types of an observed strategy

In a generic helper, use the strategy’s associated types, such as `A.Graph`
and `A.Distance`. If you already have a concrete observed type, use
`Wrapped` to name the strategy underneath it. For example, several algorithm
protocols declare `Graph` and `Weight`. With `Fares` below, `Fares.Wrapped.Graph`
and `Fares.Wrapped.Weight` select Dijkstra’s types.

The direct edge below takes one hop and costs nine. The cheapest route
goes through vertex 1 and costs five. The same helper returns a row of
`Int` hop counts for BFS and a row of `UInt` costs for Dijkstra.

```swift
import Graphs

typealias Network = WeightedGraph<Int, UInt>
typealias Fares = ObservedAlgorithm<Dijkstra<Network, UInt>>
let graph = Fares.Wrapped.Graph {
    (0, 1, 2)
    (1, 2, 3)
    (0, 2, 9)
}

func costs<A: ShortestDistancesAlgorithm>(using strategy: ObservedAlgorithm<A>) -> [Int: A.Distance]
where A.Graph == Network {
    graph.shortestDistances(from: 0, using: strategy)
}

let bfs = BreadthFirstSearch<Network>()
let dijkstra: Fares = Dijkstra(weight: .value).observing { print($0) }
let hops = costs(using: bfs.observing { print($0) })
let weights: [Int: Fares.Wrapped.Weight] = costs(using: dijkstra)
precondition(hops[2] == 1 && weights[2] == 5)
```

For the result of a particular operation, an observed strategy exposes
`Distance` for a row of shortest distances, `GoalDistance` for a goal query,
and `SolutionDistance` for an anytime solution. Each name is available when
the strategy supports that operation.

### Observe a configured strategy

Choose the strategy’s options before calling `observing`. An observer receives the events of the resulting strategy. For example, after selecting a vertex ordering, the coloring events describe the order in which the greedy rule actually runs.

```swift
let colors = graph.coloring(
    using: .greedy().ordered(using: .smallestLastVertex()).observing { event in
        if case .vertexExamined(let vertex) = event { print(vertex) }
    }
)
```

This example uses Analysis. To observe the ordering itself, attach a handler to the inner ordering strategy. A composite tree check similarly lets you observe one of its inner tests or the outer decision. An inner test that the outer strategy skips produces no events.

## Observation and decisions

Observation is passive: attaching a handler never changes an algorithm result.
Behavior-changing decisions use a separate, explicitly named policy. Breadth-
and depth-first traversal expose `allowingTraversal`:

```swift
let result = graph.traverse(
    from: source,
    using: BreadthFirstSearch<AdjacencyList>()
        .allowingTraversal { candidate in
            candidate.to != blockedVertex
        }
        .observing(.vertexDiscovered) {
            print($0)
        }
)
```

A caller can also configure a search after attaching an observer. The returned search keeps the handler and the original search can still be reused with its original policy.

```swift
let observed = graph.searchStrategy(.bfs())
    .observing(.vertexDiscovered) { print($0) }
let restricted = observed.configuring { search in
    search.allowing { _, to in to != blockedVertex }
}
let visits = graph.search(from: source, using: restricted)
```

Repeated traversal policies are evaluated in attachment order with veto
semantics. Evaluation stops at the first `false` result.

### Reusing endpoint policies

Use `.allowing` or `.disallowing` with a closure that receives the current vertex and proposed destination. A rejected step leaves other routes to the same destination available. The initial source can still be visited even when it is excluded as a destination.

When you save a strategy in a local variable, `roads.searchStrategy(.bfs())` lets Swift infer the graph type. You can reuse the strategy for traversal and shortest paths. Each call starts its own search.

Run `swift run SearchLimits` to apply the same road closure to three searches. The weighted example uses the Pathfinding trait.

@Snippet(path: "Graphs/Snippets/SearchLimits")

Use `.excluding(["Bridge"])` directly for a single search. Chain rules in evaluation order. For example, `.excluding(["Bridge"]).allowing { from, to in … }` checks the destination first. For a rule that needs the edge or traversal snapshot, use the single-candidate form of `allowingTraversal` on BFS or DFS. In BFS, that rule selects a ``ContextualBreadthFirstSearch``. You can still observe visits, ask for a single path or save a predecessor tree. To count paths or retain all tied predecessors, use endpoint rules, `withinHops` or a graph filtered by edge.

Dijkstra, uniform-cost search and A* check endpoint policies before evaluating an edge weight. Observers see rejected candidates as unrelaxed edges.

Uniform-cost search examines edges into settled vertices but skips their policy checks, weight reads and relaxation events. Use `.dijkstra(weight: cost).skippingSettledDestinations()` to select this behavior. Calling `skippingSettledDestinations()` on a configured Dijkstra strategy preserves its limits and endpoint rules.

### Attach a goal to a strategy

Use `until` when several destinations would work. For example, a driver can
finish at either the depot or the station.

```swift
let roads = WeightedGraph<String, UInt> {
    ("Market", "Depot", 9)
    ("Market", "Bridge", 2)
    ("Bridge", "Station", 1)
}

let route = roads.shortestPath(
    from: "Market",
    using: .dijkstra(weight: .value).until { $0 == "Depot" || $0 == "Station" }
)
// Market → Bridge → Station
```

Dijkstra stops when it settles a matching vertex. Bellman–Ford compares final
distances, since a later edge can lower the cost. For all tied routes, use
`.dijkstra(weight: .value).recordingAllPredecessors().until { … }` with
`allShortestPaths(from:using:)`.

A stored strategy can answer several queries. Apply limits and traversal
rules before attaching the goal. Observers work on either side of `until`.

```swift
let nearby = Dijkstra<WeightedGraph<String, UInt>, UInt>(weight: .value)
    .withinCost(5)
    .until { $0 == "Station" }
let cost = roads.shortestDistance(from: "Market", using: nearby)  // 3
let trip = roads.shortestPath(from: "Bridge", using: nearby)      // Bridge → Station
```

Calling `nearby.until { … }` returns a strategy with a new goal and leaves
`nearby` unchanged. An explicit `to:` or `until:` argument on the graph
takes precedence for that call. For example, the same strategy can collect
every cheapest route to the nearest stop and stream routes to a specific stop.

```swift
let stops = Dijkstra<WeightedGraph<String, UInt>, UInt>(weight: .value)
    .recordingAllPredecessors()
    .until { $0 == "Depot" || $0 == "Station" }
let nearest = roads.allShortestPaths(from: "Market", using: stops)
let toDepot = roads.shortestPathSequence(from: "Market", to: "Depot", using: stops)
```

### Break ties consistently

When two routes have the same number of hops, BFS chooses the first one it
discovers. Here both routes to Market take two hops. Sorting destinations
alphabetically puts Bridge before Park.

```swift
let crossings = WeightedGraph<String, UInt> {
    ("Home", "Park", 1)
    ("Home", "Bridge", 1)
    ("Park", "Market", 1)
    ("Bridge", "Market", 1)
}

let ordered = crossings.orderingOutgoingEdges { $0.destination < $1.destination }
let routes = ordered.memoized(capacity: 128)
let viaBridge = routes.shortestPath(from: "Home", to: "Market")
let firstRoad = routes.edge(from: "Home", to: "Bridge")
let returnRoad = routes.reversed().edge(from: "Bridge", to: "Home")
```

The sort is stable and preserves parallel edges. Sorting a row of degree d
costs O(d log d). Traversal and endpoint lookup share the sorted row while
it remains cached. A lookup can still scan up to d edges.

Both lookups choose the same road. Reversing the view swaps the endpoints
of the query while preserving Home’s original outgoing order.

## Bounding search work

A discovery limit counts vertices as they enter the search, including the
source. An expansion limit counts the vertices the search examines.
In the `SearchLimits` example, with all roads open, BFS discovers Park,
Bridge and Depot while examining only Home. Stopping after one expansion leaves
all three neighbors unexamined. A missing visit in a limited search does
not prove that a destination is unreachable.

BFS drains its queue after reaching a discovery limit without reading
more edges. DFS examines each vertex on discovery, so its two limits
coincide. It finishes the active stack in the requested order.

Dijkstra, uniform-cost search and A* skip stale queue entries without
charging the expansion budget. When a cheaper route reopens a vertex,
A* counts the next examination as another expansion.

### Choose a limit

| Question | Modifier on the strategy passed to `search` | What it bounds |
| --- | --- | --- |
| Which vertices are at most three steps away? | `.bfs().withinHops(3)` | Shortest allowed hop count |
| How deep can this DFS branch go? | `.dfs().withinDepth(3)` | Depth of the current search tree |
| Which vertices can DFS reach within three steps, even if it takes a detour first? | `.dfs().withinDepth(3, revisiting: .whenShallower)` | Depth of the shortest allowed route to each vertex |
| Which trips cost at most 30? | `.dijkstra(weight: cost).withinCost(30)` | Accumulated cost, also available on uniform-cost search and A* |
| How many vertices may enter the search? | `.stoppingAfterDiscovering(100)` | BFS and DFS discoveries, including the source |
| How much work may the search do? | `.stoppingAfterExpanding(100)` | Vertex examinations in BFS, DFS, Dijkstra, uniform-cost search and A* |

By default, DFS keeps finished vertices closed. With ``DepthFirstRevisitPolicy/whenShallower``, a shorter route reopens a finished vertex. Observers see each discovery, and `search` with `.dfs()` yields a snapshot each time the vertex finishes. Earlier snapshots retain their paths. Ordered searches and traversals list the vertex once, at its first occurrence in the requested order.

Ordinary DFS traversal returns every examined edge. With `.whenShallower`, it returns the tree edges used to discover or reopen vertices. Repeated depth limits keep the smallest bound and the last explicit revisit policy.

For a generic helper, constrain the strategy to ``TraversalConfigurable`` for endpoint rules, ``DiscoveryLimitConfigurable`` or ``ExpansionLimitConfigurable`` for work budgets, or ``CostLimitConfigurable`` for accumulated cost.

Each iterator gets a fresh budget. With zero discoveries or expansions, the search skips the source and yields no visits. A* skips the source heuristic and priority calculation. A saved search reports `isComplete == false`, even for an isolated source.

A zero hop, depth or cost limit still includes the source. Repeated limits of the same kind use the tighter bound. Use `prefix(_:)` when you only need to limit the number of results consumed. One visit can require examining many edges.

For one goal, use `graph.shortestPath(from: start, to: goal, using: .dijkstra(weight: cost).withinCost(30))`. The same limit works on `shortestDistance` and with A*. Both strategies can apply a traversal policy before reading costs. A route at the limit can still follow zero-cost edges. Dijkstra also accepts these rules when computing a distance map or saving predecessor edges. Vertices beyond the limit are absent from the map and have infinite distance in a saved result. See <doc:ReusingResults> to keep the search for more queries.

## Lazy algorithms

Search sequences publish events only after iteration begins. Creating an
iterator may publish initialization events, such as discovery of a traversal's
source; subsequent events arrive as the iterator advances. Abandoning an
iterator does not synthesize completion events, and each new iterator starts
with independent algorithm state:

```swift
let search = BreadthFirstSearchVisits(on: graph, from: source)
    .observing(.vertexExamined) {
        print($0)
    }

var iterator = search.makeIterator()
_ = iterator.next() // Publishes only the events needed for this result.
```

### Limiting accumulated cost

Use `withinCost(_:)` on lazy Dijkstra, uniform-cost and A* searches.
An edge that would exceed the limit emits `edgeNotRelaxed` and leaves the
destination eligible for a cheaper route. A path at the limit can still
continue across zero-cost edges. A* checks the distance already traveled
before computing the candidate's heuristic or queue priority.

## Event contracts

- Events are delivered synchronously on the algorithm's executing thread.
- Handlers are nonthrowing. Handle fallible telemetry inside the handler.
- Event order follows algorithm state transitions and graph iteration order.
- An unobserved algorithm keeps a `nil` observation and does not construct
  event values.
- The observed algorithm value retains its handlers and can be reused across
  executions; each execution owns independent algorithm state.
- Reentrant execution from an observation is unsupported.

Each algorithm documents its `Event` enum and `EventCases` selectors beside the
implementation. Event payloads describe the algorithm state at the documented
emission boundary and do not expose mutable algorithm workspace.

## Defining observable algorithms

Algorithm protocols inherit `AlgorithmObserving` and accept an optional typed
observation:

```swift
public protocol ExampleAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph
    associatedtype Event

    func run(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Result
}
```

An implementation publishes semantic events at state-transition boundaries:

```swift
public enum Event {
    case vertexExamined(Vertex)
    case edgeRelaxed(EdgeRelaxation<Edge, Weight>)
    case vertexFinished(Vertex)
}

observation?.receive(.vertexExamined(vertex))
```

A client package that defines an operation can add it to `ObservedAlgorithm` with a conditional conformance. The wrapper supplies the base strategy and combines its attached handlers with the observer passed for this invocation.

```swift
protocol EdgeCountStrategy: AlgorithmObserving {
    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int
}

extension ObservedAlgorithm: EdgeCountStrategy where Base: EdgeCountStrategy {
    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int {
        withObservation(observation) { base, combined in
            base.count(in: graph, observation: combined)
        }
    }
}
```

Every conforming strategy can now use `counter.observing { print($0) }.count(in: graph, observation: nil)`. The forwarding closure returns the operation’s result and propagates any error it throws.

## See Also

- <doc:AlgorithmInterfaces>
- <doc:Architecture>
- <doc:AddingAnAlgorithm>
