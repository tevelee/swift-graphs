# Choosing a Lazy Graph Query

Ask for one route, component, clique or source row at a time and stop when you have enough.

## Choose the answer you need

A passenger wants to get to the park quickly and avoid a closed bridge.
Whether a slower trip is acceptable determines which query to use.

- **Only show trips tied for the best time.** Use `roads.lazy.allShortestPaths` and
  filter the ties. If every fastest trip crosses the bridge, the list is empty.
- **Allow a slower trip.** Use `roads.allPaths` with Yen and take the first trip
  that avoids the bridge. Yen yields simple paths in nondecreasing cost order.
  If the bridge is closed for every query, you can also remove it from the search
  with a filtered graph view before asking for a shortest path.

Run `swift run LazyResults` with Pathfinding, enabled by default. Both trips via
Bridge and Market take four minutes. The direct trip takes six.

@Snippet(path: "Graphs/Snippets/LazyResults")

If the trip from Market to Park took six minutes, the only fastest route
would cross the bridge. Filtering the fastest routes would leave an empty
list. Yen would still find the six-minute direct trip.

## Match the call to the question

| What do you want to keep? | Call | Built-in support |
| --- | --- | --- |
| Any one route with the fewest hops | `g.shortestPath(from: a, to: b)` | Core |
| Every minimum-hop route in an array | `g.allShortestPaths(from: a, to: b)` | Core |
| Minimum-hop routes on demand | `g.lazy.allShortestPaths(from: a, to: b)` | Core |
| Minimum-cost routes on demand | `g.lazy.allShortestPaths(from: a, to: b, weight: .value)` | Pathfinding |
| Just the number of minimum-hop routes | `g.shortestPathCount(from: a, to: b, using: .bfs())` | Core |
| Predecessors for several destinations | `g.shortestPaths(from: a, using: .bfs().recordingAllPredecessors())` | Core |

The unweighted call counts edges even when the graph stores a cost. The weighted
call uses Dijkstra with nonnegative costs. Parallel edges can give distinct
routes with the same vertex list. Inspect `path.edges` to distinguish them.

For a configured search, pass a strategy that records all optimal predecessors.
This example limits the search to two hops. The prefix then limits the display
to one matching route.

```swift
import Graphs

let roads = InlineGraph(edges: [
    ("Home", "Bridge"), ("Bridge", "Park"),
    ("Home", "Market"), ("Market", "Park")
])
let choices = roads.lazy.allShortestPaths(
    from: "Home", to: "Park",
    using: .bfs().withinHops(2).recordingAllPredecessors()
)
let open = choices.filter { !$0.vertices.contains("Bridge") }
precondition(Array(open.map(\.vertices).prefix(1)) == [["Home", "Market", "Park"]])
```

## Switch between a collected answer and a stream

| Question | Collected answer | One element at a time | Built-in support |
| --- | --- | --- | --- |
| Which vertices belong together if direction is ignored? | `g.connectedComponents()` | `g.lazy.connectedComponents()` | Connectivity |
| Which vertices can reach each other? | `g.stronglyConnectedComponents()` | `g.lazy.stronglyConnectedComponents()` | Connectivity |
| Which groups are maximal cliques? | `g.cliques()` | `g.lazy.cliques()` | Cliques |
| Which routes start at each vertex? | `g.shortestPathsForAllPairs(repeating: .bfs())` | `g.lazy.shortestPathsForAllPairs(repeating: .bfs())` | Core |

The collected components include a membership index. Each element of a
component stream is just an array of vertices. For distances alone, use
`g.lazy.shortestDistancesForAllPairs(repeating: .bfs())` and collect the
rows with `Array` if you want to keep them all.

## Find a group of vertices

With Connectivity, ask for a weak component when edge direction is irrelevant.
Use a strong component when every member must be able to reach every other member.
In this network a shuttle can go from Pier to Beach but cannot return.

```swift
import Graphs

let shuttles = InlineGraph(edges: [
    ("Hub", "Pier"), ("Pier", "Hub"), ("Pier", "Beach")
])
let district = shuttles.lazy.connectedComponents().first { $0.contains("Hub") }
let roundTrips = shuttles.lazy.stronglyConnectedComponents(using: .tarjan())
    .first { $0.contains("Hub") }
precondition(Set(district ?? []) == ["Hub", "Pier", "Beach"])
precondition(Set(roundTrips ?? []) == ["Hub", "Pier"])
```

The built-in lazy choices are `connectedComponents(using: .dfs())` and `stronglyConnectedComponents(using: .tarjan())`.
Omit `using:` for those defaults. Tarjan yields each component after the
components it leads to. On a bidirectional graph, the collected
`stronglyConnectedComponents()` uses Kosaraju and gives the opposite topological order.
Choose `stronglyConnectedComponents(using: .tarjan())` for the same ordering as the stream.
Keep a collected partition for repeated membership queries and use its own
component indices throughout.

## Find a team whose members all know each other

With the Cliques trait, use Bron–Kerbosch to look for a team of at least four
that includes member 1. Members 4 and 5 each know the first three members but
have never met each other. Either can fill the fourth seat.

```swift
import Graphs

let network = InlineGraph(edges: [
    (1, 2), (1, 3), (2, 3),
    (1, 4), (2, 4), (3, 4),
    (1, 5), (2, 5), (3, 5)
])
let teams = network.lazy.cliques(using: .bronKerbosch().containing(1).minimumSize(4))
let candidates = teams.makeIterator()
let first = candidates.next()
let second = candidates.next()
let groups = [first, second].compactMap { $0 }.map { Set($0) }
precondition(Set(groups) == [[1, 2, 3, 4], [1, 2, 3, 5]])
precondition(candidates.next() == nil)
```

`network.lazy.cliques()` accepts an edge in either direction. Add
`.requiringReciprocalEdges()` to the strategy to require both directions.
Putting `.containing(1)` and `.minimumSize(4)` on the strategy lets the search
skip unpromising branches. A Swift filter can only discard a clique after
the algorithm has produced it.

A **maximal** clique cannot grow by adding a vertex. The first maximal clique
you see can be smaller than the largest clique in the graph.

## Compare one origin at a time

All-pairs queries take `repeating:` because each source runs its own search.
For a list of stops with a direct service to the Pier, distance rows suffice.
To find an itinerary from any stop exactly two rides away, choose path rows
to retain predecessor edges.

```swift
import Graphs

let shuttles = InlineGraph(edges: [
    ("Hub", "Pier"), ("Hill", "Hub"), ("Pier", "Beach")
])
let distances = shuttles.lazy.shortestDistancesForAllPairs(repeating: .bfs())
let direct = distances.filter { $0.isComplete && $0["Pier"] == 1 }
precondition(Array(direct.map(\.source)) == ["Hub"])

let paths = shuttles.lazy.shortestPathsForAllPairs(repeating: .bfs())
let twoRides = paths.first { $0.status == .complete && $0.distance(to: "Pier") == .finite(2) }
precondition(twoRides?.path(to: "Pier")?.vertices == ["Hill", "Hub", "Pier"])
```

Rows follow vertex order. Finding the first match runs one search per
source up to and including Hill. If you already know the origin, call
`shuttles.shortestPaths(from: "Hill", using: .bfs())` directly.

A missing distance on an incomplete row can still be reachable. For strategies
that detect negative cycles, inspect a path row's `status` to distinguish
`.negativeCycle` from `.incomplete`. A successful row answers for that source
alone. Use the collected all-pairs table when you need a single status for the
whole graph.

## See Also

- <doc:UnderstandingLaziness>
- <doc:ReusingResults>
- <doc:AlgorithmsCatalog>
- ``LazyGraphQueries``
