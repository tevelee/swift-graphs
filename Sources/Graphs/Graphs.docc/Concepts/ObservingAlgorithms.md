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
let algorithm = BFSTraversal<AdjacencyList>()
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

## Composition

Attach multiple observations by chaining `observing`. Handlers run
synchronously in attachment order before the algorithm continues:

```swift
let algorithm = BFSTraversal<AdjacencyList>()
    .observing { metrics.record($0) }
    .observing { logger.log($0) }
```

Composition is implemented once by `AlgorithmObservation`; individual
algorithms only define their event vocabulary and emission sites.

## Observation and decisions

Observation is passive: attaching a handler never changes an algorithm result.
Behavior-changing decisions use a separate, explicitly named policy. Breadth-
and depth-first traversal expose `allowingTraversal`:

```swift
let result = graph.traverse(
    from: source,
    using: BFSTraversal<AdjacencyList>()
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
let observed = BFSSearch<AdjacencyList>()
    .observing(.vertexDiscovered) { print($0) }
let restricted = observed.configuring { search in
    search.allowingTraversal { _, to in to != blockedVertex }
}
let visits = graph.search(from: source, using: restricted)
```

Repeated traversal policies are evaluated in attachment order with veto
semantics. Evaluation stops at the first `false` result.

### Reusing endpoint policies

A `TraversalPolicy` checks the current vertex and proposed destination. A rejected
step leaves other routes to the same destination available. The initial source
does not need to pass the predicate.

```swift
let rules = TraversalPolicy<String>.excluding(["Closed"]).allowing { from, to in
    from != "Park" || to != "Market"
}
let nearby = roads.search(from: "Home", using: .bfs().applying(rules).withinHops(3))
let route = roads.search(from: "Home", using: .dijkstra(weight: .unit).applying(rules))
```

BFS bounds the number of hops along a shortest allowed route. For DFS,
`withinDepth(_:)` caps the depth of the current search tree. A finished vertex
stays finished even if a shorter route appears later. Use
`depthLimitedDFS(maxDepth:)` for a traversal that revisits such vertices.
Dijkstra, uniform-cost search and A* check endpoint policies before evaluating
an edge weight. Observers see rejected candidates as unrelaxed edges.

## Lazy algorithms

Search sequences publish events only after iteration begins. Creating an
iterator may publish initialization events, such as discovery of a traversal's
source; subsequent events arrive as the iterator advances. Abandoning an
iterator does not synthesize completion events, and each new iterator starts
with independent algorithm state:

```swift
let search = BreadthFirstSearch(on: graph, from: source)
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

## Bounding search work

`stoppingAfterDiscovering(_:)` counts the source and each newly accepted vertex.
BFS finishes the queued vertices without asking for more edges. DFS finishes
its active stack in the requested order.

`stoppingAfterExpanding(_:)` counts vertex examinations. BFS can discover more
vertices than it examines. DFS examines vertices on discovery, so the two
limits coincide. Dijkstra, uniform-cost search and A* ignore stale queue
entries. A* charges a new examination when a cheaper route reopens a vertex.

Each iterator starts with a fresh budget. Repeated limits take the smaller
value. Zero yields no visits. An exhausted budget can leave reachable vertices
unvisited, so a missing result does not prove that no path exists.
