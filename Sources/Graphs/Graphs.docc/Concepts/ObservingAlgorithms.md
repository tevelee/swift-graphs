# Observing Algorithms

Observe graph algorithms through typed, synchronous event streams.

## Overview

Attach a handler to a strategy before passing it to a graph operation.
Here Dijkstra first finds a direct road costing four, then improves the
route to cost two via vertex 2. The return road from 2 to 0 cannot beat
the starting cost of zero. Use `.edgeRelaxed` to see improvements and
`.edgeNotRelaxed` to see which edges left the distance unchanged.

```swift
import Graphs

let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 4), (0, 2, 1), (2, 1, 1), (2, 0, 1)])
var examined: [Int] = []
var unchanged: [Int] = []

let path = roads.shortestPath(
    from: 0,
    to: 1,
    using: .dijkstra(weight: .value)
        .observing(.vertexExamined) { examined.append($0) }
        .observing(.edgeRelaxed) { print($0.edge, $0.newCost) }
        .observing(.edgeNotRelaxed) { edge in
            if let stop = roads.destination(of: edge) { unchanged.append(stop) }
        }
)
precondition(path?.vertices == [0, 2, 1])
precondition(examined == [0, 2, 1])
precondition(unchanged == [0])
```

The selector follows the events the algorithm emits. Uniform-cost search skips
edges into settled vertices without reporting a relaxation outcome. Bidirectional
Dijkstra includes the search direction with the edge. Custom event streams
can support the selector by conforming to ``EdgeNotRelaxedEvent``.

## Pause between events

With Pathfinding, Dijkstra and uniform-cost searches let you request a single
event at a time. This is useful when stepping through a relaxation. The
ordinary visit iterator finishes the vertex’s outgoing row before it yields.

```swift
import Graphs

let roads = WeightedGraph<Int, UInt> { (0, 1, 4) }
let search = roads.search(from: 0, using: .dijkstra())
var events = search.events().makeIterator()
let source = events.next()       // vertexExamined(0)
let edge = events.next()         // edgeExamined, before reading its cost
let improvement = events.next()  // edgeRelaxed, new cost 4
```

A request may skip stale queue entries or an edge with no relaxation event.
A graph view can also build a whole row when the search opens it. Keep the
iterator to resume the search. Iterating the visits or creating another event
iterator starts a separate run. Attached observers receive each event before
the iterator returns it. For custom searches, adopt ``EventIterableSearch``
only if the search can pause between individual events.

## Observe completion order

A depth-first search finishes each vertex after its descendants. Use
`.vertexFinished` to collect that order as the search runs.

```swift
import Graphs

let jobs = InlineGraph(edges: [("Build", "Test"), ("Test", "Publish")])
var finished: [String] = []
_ = jobs.traverse(from: "Build", using: .dfs().observing(.vertexFinished) { finished.append($0) })
precondition(finished == ["Publish", "Test", "Build"])
```

The selector follows the algorithm’s event order. For example, a breadth-first
search finishes the same vertices in the order Build, Test, Publish.
A custom event stream can support the selector by conforming to ``VertexFinishedEvent``.

To handle several kinds of events together, switch over the strategy’s
`Event` enum. Read the visits to advance the search.

```swift
import Graphs

let roads = InlineGraph(edges: [(0, 1), (1, 2)])
let search = roads.searchStrategy(.bfs()).observing { event in
    switch event {
    case .vertexDiscovered(let vertex):
        print("discovered", vertex)
    case .edgeExamined(let edge):
        print("examined", edge)
    default:
        break
    }
}
for visit in roads.search(from: 0, using: search) {
    print(visit.currentVertex)
}
```

A later release can add events, so always end the switch with `default`. Use
`@unknown default` instead when you handle every current case and want the compiler
to tell you about new ones. In the Swift 6 language mode, recent compilers require one
of the two.

### Select a strategy-specific event

Type `.cases().` inside `observing` to see the selectors for the current event
stream. The strategy supplies the event type, even after you attach another
observer. For example, with the Routing trait, `.vertexExamined` reports a
stop. The timetable search’s `.cases().settled` reports both the stop and its
earliest arrival time.

```swift
import Graphs

let line = WeightedGraph<String, Int>(edges: [("Pier", "Park", 4), ("Park", "Museum", 3)])
var arrivals: [String: Int] = [:]
let trip = line.earliestArrival(
    from: "Pier", to: "Museum",
    using: .timeDependentDijkstra(departingAt: 10, arrival: { edge, time in time + line[edge] })
        .observing(.cases().settled) { arrivals[$0.vertex] = $0.time }
)
precondition(arrivals["Park"] == 14 && trip?.time == 17)
```

Use a shared selector such as `.vertexExamined` when a generic helper knows
only that the event conforms to ``VertexExaminedEvent``. To save a selector
without a strategy at the call site, use the full name, such as
`TimeDependentDijkstra<WeightedGraph<String, Int>, Int>.EventCases.settled`.

### Give a custom event its own menu

Conform your event to ``HasEventCases``. Each static property on `Cases`
returns an ``AlgorithmEventCase`` that extracts a payload or returns `nil`
for other events. If your strategy already groups selectors in `EventCases`,
write `typealias Cases = EventCases` inside the event.

```swift
import Graphs

enum Delivery: HasEventCases {
    case arrived(String)
    case finished

    enum Cases {
        static var arrived: AlgorithmEventCase<Delivery, String> {
            .init {
                guard case .arrived(let stop) = $0 else { return nil }
                return stop
            }
        }
    }
}

func logStops<A: AlgorithmObserving>(_ strategy: A) -> ObservedAlgorithm<A> where A.Event == Delivery {
    strategy.observing(.cases().arrived) { print($0) }
}
```

### Forward events to another task

Observation runs synchronously. To process events in another task, yield them
to an `AsyncStream`. Built-in event enums are `Sendable` when the values in
their cases are `Sendable`. The graph and observer can stay in the calling task.

```swift
import Graphs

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

The stream buffers every event by default. If a display only needs the
latest examined vertex, select `.vertexExamined` **before** buffering.
Otherwise a later event such as `vertexFinished` can replace the vertex
update before the display reads it.

Here the display reads once after the search finishes. The one-element
buffer keeps vertex 1, the last vertex Dijkstra examined.

```swift
import Graphs

let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 4), (0, 2, 1), (2, 1, 1)])
let (updates, sink) = AsyncStream<Int>.makeStream(bufferingPolicy: .bufferingNewest(1))
let route = roads.shortestPath(
    from: 0, to: 1,
    using: .dijkstra().observing(.vertexExamined) { vertex in sink.yield(vertex) }
)
sink.finish()

var displayed: [Int] = []
for await vertex in updates { displayed.append(vertex) }
precondition(displayed == [1] && route?.vertices == [0, 2, 1])
```

### Observe completed components

With the Connectivity trait, use `.componentFinished` to handle a whole
component at once. In this network, ignoring direction connects all three
stops. Only A and B have routes to each other, so C forms a strong
component of its own.

```swift
import Graphs

let roads = InlineGraph(edges: [("A", "B"), ("B", "A"), ("B", "C")])
var sizes: [Int] = []
let record = { (group: [String]) in sizes.append(group.count) }

_ = roads.connectedComponents(using: .unionFind().observing(.componentFinished, record))
precondition(sizes == [3])
sizes.removeAll()
_ = roads.stronglyConnectedComponents(using: .tarjan().observing(.componentFinished, record))
precondition(sizes.sorted() == [1, 2])
```

Depth-first search and Tarjan can report a component while other vertices
remain unexplored. Union-find reports its groups after reading all edges.
Kosaraju reports each group during its second pass. On `lazy.connectedComponents()`
and `lazy.stronglyConnectedComponents()`, attach `observing(.componentFinished)` before
a filter to count every group the traversal produces, including rejected groups.
Custom event streams can conform to
``ComponentFinishedEvent``. See <doc:UnderstandingLaziness> for a worked
example that counts search and reconstruction events separately.

### Observe color assignments

With the Analysis trait, use `.colorAssigned` to update a display as each vertex receives a color.
The same handler works with greedy, sequential, DSatur and Welsh–Powell coloring.
A vertex left uncolored when a palette runs out produces no assignment.

```swift
import Graphs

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
import Graphs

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

Chain `observing` calls to run handlers synchronously in attachment order.
Use an `AlgorithmObservation` to share a handler across strategies with the
same event type. Reusing the strategy keeps both handlers and starts a fresh
search each time.

```swift
import Graphs

typealias Roads = WeightedGraph<Int, UInt>
let roads = Roads(edges: [(0, 1, 4), (1, 2, 1)])
var discoveries: [Int] = []
let metrics = AlgorithmObservation<BreadthFirstSearch<Roads>.Event> { event in
    if case .vertexDiscovered(let vertex) = event { discoveries.append(vertex) }
}
let search = BreadthFirstSearch<Roads>()
    .observing(metrics)
    .observing(.vertexDiscovered) { print($0, discoveries.count) }

_ = Array(roads.search(from: 0, using: search))
_ = Array(roads.search(from: 1, using: search))
precondition(discoveries == [0, 1, 2, 1, 2])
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
import Graphs

let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (1, 2, 1)])
let colors = graph.coloring(
    using: .greedy().ordered(using: .smallestLastVertex()).observing { event in
        if case .vertexExamined(let vertex) = event { print(vertex) }
    }
)
```

This example uses Analysis. To observe the ordering itself, attach a handler to the inner ordering strategy. A composite tree check similarly lets you observe one of its inner tests or the outer decision. An inner test that the outer strategy skips produces no events.

## Observation and decisions

Use an observation to record discoveries. To decide which steps a traversal
can take, give BFS or DFS a policy with `allowingTraversal`. Here the traversal
skips the blocked vertex and can still reach vertex 2 directly.

```swift
import Graphs

let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
let blockedVertex = 1
let result = graph.traverse(
    from: 0,
    using: graph.searchStrategy(.bfs())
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
import Graphs

let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
let blockedVertex = 1
let observed = graph.searchStrategy(.bfs())
    .observing(.vertexDiscovered) { print($0) }
let restricted = observed.configuring { search in
    search.allowing { _, to in to != blockedVertex }
}
let visits = graph.search(from: 0, using: restricted)
precondition(visits.map(\.currentVertex) == [0, 2])
precondition(graph.search(from: 0, using: observed).map(\.currentVertex) == [0, 1, 2])
```

Repeated traversal policies are evaluated in attachment order with veto
semantics. Evaluation stops at the first `false` result. Inside
`withTaskCancellation`, if a rule cancels the task, the search skips
the remaining rules even when that rule returns `true`.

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
import Graphs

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
import Graphs

let roads = WeightedGraph<String, UInt>(edges: [
    ("Market", "Depot", 9), ("Market", "Bridge", 2), ("Bridge", "Station", 1)
])
let nearby = Dijkstra<WeightedGraph<String, UInt>, UInt>(weight: .value)
    .withinCost(5)
    .until { $0 == "Station" }
let cost = roads.shortestDistance(from: "Market", using: nearby)
let trip = roads.shortestPath(from: "Bridge", using: nearby)
precondition(cost == 3 && trip?.vertices == ["Bridge", "Station"])
```

Calling `nearby.until { … }` returns a strategy with a new goal and leaves
`nearby` unchanged. You can also replace a goal after attaching observers.
The updated strategy keeps the handlers in their original order.

```swift
import Graphs

let roads = InlineGraph(edges: [("Market", "Bridge"), ("Bridge", "Station")])
var examined: [String] = []
var route = BreadthFirstSearch<InlineGraph<String, SimpleEdge<String>>>()
    .until { $0 == "Bridge" }
    .observing(.vertexExamined) { examined.append($0) }
route = route.until { $0 == "Station" }
let distance = roads.shortestDistance(from: "Market", using: route)
precondition(distance == 2 && examined == ["Market", "Bridge", "Station"])
```

In generic code, use ``ReplaceableSearchGoal`` to update a strategy in place
and ``HasSearchGoal`` when you only need to read the predicate.

An explicit `to:` or `until:` argument on the graph takes precedence for
that call. For example, the same strategy can collect every cheapest
route to the nearest stop and stream routes to a specific stop.

```swift
import Graphs

let roads = WeightedGraph<String, UInt>(edges: [
    ("Market", "Depot", 9), ("Market", "Bridge", 2), ("Bridge", "Station", 1)
])
let stops = Dijkstra<WeightedGraph<String, UInt>, UInt>(weight: .value)
    .recordingAllPredecessors()
    .until { $0 == "Depot" || $0 == "Station" }
let nearest = roads.allShortestPaths(from: "Market", using: stops)
let toDepot = roads.lazy.allShortestPaths(from: "Market", to: "Depot", using: stops)
```

### Break ties consistently

When two routes have the same number of hops, BFS chooses the first one it
discovers. Here both routes to Market take two hops. Sorting destinations
alphabetically puts Bridge before Park.

```swift
import Graphs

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
import Graphs

let graph = InlineGraph(edges: [(0, 1), (1, 2)])
var examined: [Int] = []
let search = BreadthFirstSearchVisits(on: graph, from: 0)
    .observing(.vertexExamined) { examined.append($0) }

var iterator = search.makeIterator()
precondition(examined.isEmpty)
_ = iterator.next()
precondition(examined == [0])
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

A client can define a strategy protocol that inherits `AlgorithmObserving`.
Choose an event type and accept a typed observation when the operation runs.
This counter publishes the number of edges once it has read the graph.

To make `observing` work with your operation, give `ObservedAlgorithm` a
conditional conformance to the same protocol. Call `withObservation` to
pass the attached handlers and the caller’s handler to the wrapped strategy
in that order.

```swift
import Graphs

protocol EdgeCountStrategy: AlgorithmObserving {
    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int
}

struct EdgeCounter: EdgeCountStrategy {
    typealias Event = Int

    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Int>?) -> Int {
        let total = graph.edgeCount
        observation?.receive(total)
        return total
    }
}

extension ObservedAlgorithm: EdgeCountStrategy where Base: EdgeCountStrategy {
    func count(in graph: AdjacencyList, observation: AlgorithmObservation<Event>?) -> Int {
        withObservation(observation) { base, combined in
            base.count(in: graph, observation: combined)
        }
    }
}

var roads = AdjacencyList()
let home = roads.addVertex()
let school = roads.addVertex()
roads.addEdge(from: home, to: school)

var calls: [String] = []
let counter = EdgeCounter().observing { calls.append("attached \($0)") }
let total = counter.count(in: roads, observation: .init { calls.append("caller \($0)") })
precondition(total == 1)
precondition(calls == ["attached 1", "caller 1"])
```

The forwarding closure returns the operation’s result and propagates any
error it throws. Pass `nil` for the caller’s observation to run only the
handlers attached to the strategy.

## See Also

- <doc:AlgorithmInterfaces>
- <doc:Architecture>
- <doc:AddingAnAlgorithm>
