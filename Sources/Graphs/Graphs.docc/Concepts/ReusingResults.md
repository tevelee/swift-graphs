# Reusing Results Across Calls

Choose how much work to save when several questions share the same graph.

## Start with the question that repeats

For one trip, call `shortestPath(from:to:)` for the fewest edges or add `weight:` for the lowest nonnegative cost. If the very same question comes up again, keep the returned path. A cache earns its keep when the inputs vary.

| What changes between calls? | Start with | What you keep |
| --- | --- | --- |
| Only the destination, and you need just the costs | `shortestDistances(from:using:)` | A distance per reachable vertex |
| Most destinations from one origin need routes | `shortestPaths(from:using:)` | Distances and predecessor edges |
| A few destinations arrive one at a time | `search(from:using:).settledPaths()` | One resumable BFS, Dijkstra or uniform-cost search |
| The same routes are displayed repeatedly | `routes.paths().memoized(capacity:)` | Completed paths by destination |
| Different starts share a set of destinations | `flowField(toward:using:)` | One reverse search for next steps and complete routes |
| Several origins compete for each destination | `fromAnyOf(sources).search(using:).settledPaths()` | One winning origin and distance per settled vertex |
| You need every cheapest route from one origin | `shortestPaths(from:using:)` with `recordingAllPredecessors()` | All optimal incoming edges for later reconstruction |
| You need separate answers for each origin | `vertexMap { … }.memoized(capacity:)` | One result or search per retained origin |
| Only generating neighbors is expensive | `graph.memoized(capacity:)` | Incidences by vertex, shared across searches |

## Search toward one destination

A shuttle timetable lists departures from each stop. To find the fewest rides
to the airport from every stop, index arrivals once and run one reverse search.

Center needs two rides. Hotel has no route to the airport because the
only shuttle serving Hotel travels there from the airport.

@Snippet(path: "Graphs/Snippets/AirportShuttles")

The ``IncomingEdgeIndex`` adds ``BidirectionalGraph`` conformance. You can also
use it for predecessor queries or bidirectional Dijkstra. It scans outgoing rows
once in vertex order and keeps each incoming row in encounter order, including
parallel edges. Forward queries still read the base. For a lazy graph, supply
all vertices with `withVertices(_:)` first. Use `memoized()` before indexing
if you also want to reuse expensive outgoing rows. Keep the topology stable
and rebuild the index whenever the set of visible edges changes.

Building the index inside `withTaskCancellation` lets cancellation stop
both the scan and the reverse search, even when a row is already in memory.
On cancellation, the call throws `CancellationError`. Consume lazy predecessor
and successor sequences inside the closure so cancellation also covers
their endpoint lookups.

## Route passengers to the nearest exit

When passengers start at different stops, use a ``FlowField`` to share
one reverse search from all exits. A sign needs only the next step.
A passenger can ask for the entire route in travel order. Both queries
use the same saved edges, even when parallel services connect two stops.
The field also acts as a distance map. Grouping stops by the number of
steps to an exit advances that same search as needed.

```swift
import Graphs

let station = InlineGraph(edges: [
    ("Platform", "Hall"), ("Hall", "East"), ("Hall", "Lobby"), ("Lobby", "West"),
])
let exits = station.indexingIncomingEdges().flowField(toward: ["East", "West"], using: .bfs())
let bySteps = ["Hall", "Lobby", "Platform"].grouped(by: exits)
precondition(bySteps[1] == ["Hall", "Lobby"])
precondition(bySteps[2] == ["Platform"])
precondition(exits.nextStep(from: "Platform") == "Hall")
precondition(exits.path(from: "Platform")?.vertices == ["Platform", "Hall", "East"])
precondition(exits.path(from: "Lobby")?.vertices == ["Lobby", "West"])
```

## Continue a search as requests arrive

A passenger first asks about Junction, then the airport. Dijkstra has already seen a direct 45-minute train to the airport when it reaches Junction. The airport distance is still tentative. A visit’s `recordedPath(to:in:)` reads that snapshot without advancing the search. Continuing the same search finds the 25-minute connection.

A visit records one predecessor per vertex. If A* reopens Junction with a cheaper route, following those predecessors can already give a cheaper route to the airport while its distance label still reflects the earlier route. Use a completed shortest-path query when the route and cost must agree.

Run `swift run ReuseRoutes` with the default traits. Dijkstra uses Pathfinding. For unit costs the same pattern works with `using: .bfs()` in core.

@Snippet(path: "Graphs/Snippets/ReuseRoutes")

Keep `routes` alive across calls. Each call to `settledPaths()` creates a fresh search. A distance becomes **settled** when the search has established its final cost. `hasReached(_:)` checks that saved state without advancing. Both `distance(to:)` and the subscript advance on demand. New requests share the same iterator and emit events only for new work.

A synchronous observer can inspect earlier results on the same `routes`.
During `vertexExamined`, the current vertex is still being processed. A nested
query for it or a later vertex returns `nil` without advancing the search.
Query again after the outer call returns. With `routes.memoized()` or
`routes.paths().memoized()`, the observer can use existing cache entries. New
reads inside the observer leave the cache unchanged, so a temporary miss
cannot hide a path that settles later.

While BFS examines Junction, the airport is still ahead. The observer sees
`nil`, then the next request for Airport advances the same search and finds
the two-hop route. The observer captures the cache weakly because the cache
already holds the search and its observer.

```swift
import Graphs

func checkConnection() {
    let line = InlineGraph(edges: [("Center", "Junction"), ("Junction", "Airport")])
    var inspect: (() -> Void)?
    let routes = line.search(
        from: "Center",
        using: .bfs().observing(.vertexExamined) { stop in
            if stop == "Junction" { inspect?() }
        }
    ).settledPaths()
    let hops = routes.memoized()
    var readings: [Int?] = []
    inspect = { [weak hops] in readings.append(hops?["Airport"]) }

    precondition(hops["Junction"] == 1)
    precondition(readings == [nil])
    precondition(hops["Airport"] == 2)
}

checkConnection()
```

The built-in property map transforms carry this rule through to their results,
even when a transform replaces `nil` with a fallback. ``ComputedVertexPropertyMap``
and ``ComputedEdgePropertyMap`` inherit the rule from their base map.
Binding a map to a graph with `graph.costs(.map(hops))` also preserves the
rule, including when you wrap the cost in `.nonnegative(...)`.

If you wrap a search in your own computed reader, check `routes.hasReached(destination)` before asking
that reader's cache for a path inside an observer.

A nearest-source search saves all its roots before the first visit. If task
cancellation interrupts that setup, create a new search with the full set of
roots. A partial set could give a destination the wrong origin. If setup
finished and cancellation interrupts a later query, the next active query
can restart from the saved roots. The graph must be able to supply its rows
again.

BFS counts hops as `Int` everywhere, in settled distances, in a visit’s `depth()` and in the limit that you pass to `withinHops`. Weighted searches keep their weight’s distance type.

Use `routes.path(to:)` to reconstruct a route from its predecessor edges. Each reconstruction takes time proportional to the path length. `paths()` exposes that operation as a property map. **Memoization** saves the result of a lookup so that the next read for the same key can skip even the reconstruction.

An unreachable destination exhausts a finite search and returns `nil`. On an infinite graph the lookup can run forever. Use `stoppingAfterExpanding(_:)` for a finite work budget when each vertex has finitely many outgoing edges. With a limit, `nil` can also mean the destination fell outside the search.

## Save a complete result

A departure board needs most destinations at once. When the graph lists
its vertices, one search can answer several questions. Bind the result to
the timetable to list reachable stops, find the nearest transfer and
reconstruct the trip to the airport.

```swift
import Graphs

let trains = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ("Center", "Airport", 45)
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let saved = trains.shortestPaths(from: "Center", using: .dijkstra(weight: .value))
let schedule = saved.bound(to: trains)

let stops = ["Junction", "Island", "Airport"]
let reachable = stops.filter(schedule.hasPath(to:))
precondition(reachable == ["Junction", "Airport"])

let transfers = Set(stops)
precondition(schedule.closestVertex(where: transfers.contains) == "Junction")
precondition(schedule.shortestDistance(where: transfers.contains) == 10)

let trip = schedule.path(to: "Airport")
precondition(saved.status == .complete && schedule.source == "Center")
precondition(schedule.tree()?.vertexCount == 3)
precondition(schedule.distance(to: "Airport")?.finiteValue == 25)
precondition(trip?.vertices == ["Center", "Junction", "Airport"])
precondition(trip?.total(using: trains.costs(.value)) == 25)
```

The filter and both transfer queries use saved distances without
reconstructing paths. The same `hasPath(to:)` predicate works on `saved`
and on a result that records all optimal predecessors. If the search stopped
early, a stop outside the saved results could be a closer transfer.

For one reconstruction, use `saved.path(to: "Airport", in: trains)` directly. Use `schedule.makePredecessorGraph()` for a mutable copy with distances as vertex values and original descriptors as edge values.

Read a route in travel order with `trip?.steps`. Each step includes its
source, edge and destination. Pass a different edge map to `total(using:)`
to price the same trip. You can compare routes with `==` or count them in
a dictionary. Paths over different parallel edges are distinct even when
they visit the same stops.

### Look up individual labels

Both `saved` and `schedule` expose the labels as read-only property maps.
The bound maps also respect the graph’s task cancellation setting.
Include Island in the graph to distinguish a known, unreachable stop from
a stop missing from the timetable.

```swift
import Graphs

let trains = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let saved = trains.shortestPaths(from: "Center", using: .dijkstra(weight: .value))
let schedule = saved.bound(to: trains)
let times = schedule.distanceMap
let arrivals = schedule.predecessorMap

precondition(times["Airport"] == .finite(25))
precondition(times["Island"] == .infinite)
precondition(times["Museum"] == nil)
precondition(arrivals["Airport"].map { trains.source(of: $0) } == "Junction")
precondition(arrivals["Center"] == nil)
```

A ``SavedPathMap`` keeps only the requested table. You can send `times` to another task if the vertex and weight are `Sendable`, even when the graph or edge descriptors are local to the original task. For `arrivals`, the vertex and edge descriptors must be `Sendable`. A cancellation-aware map checks the task reading it, so a cancelled lookup leaves the labels available for other readers.

Use `schedule.tree()` for an indexed tree with the original edge descriptors. For example, `schedule.tree()?.subtree(rootedAt: "Junction")` contains Junction and Airport. See <doc:ProducingTrees> for how the search determines parent edges.

### Tell an unfinished search from an unreachable stop

For a saved row, check `saved.status` or `schedule.status`. Only `.complete` guarantees a valid, finished row. A search that detects a reachable negative cycle can finish with `isComplete == true` and `status == .negativeCycle`. A distance-only row reports `isComplete == false` in that case because it has no usable distances.

An `.incomplete` row can still contain useful labels. If you
stop after expanding Center and Junction, the cost to Junction is final.
Airport and Island both show `.infinite` because neither has a settled
distance. Only a completed search can tell you that Island is unreachable.
The bound result’s `tree()` returns `nil` for an incomplete search, and
`allPairs.shortestPaths(repeating:)` discards the table if any row is incomplete.

For costs alone, pass an empty property map by reference. With a budget of
two expansions the search settles Center and Junction. The return value
tells you that the map is incomplete, so the missing airport entry says
nothing about reachability.

```swift
import Graphs

let trains = WeightedGraph<String, UInt> {
    ("Center", "Airport", 45)
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
var minutes: [String: UInt] = [:]
let complete = trains.shortestDistances(
    from: "Center", storingIn: &minutes.propertyMap,
    using: .dijkstra(weight: .value).stoppingAfterExpanding(2)
)
precondition(!complete)
precondition(minutes == ["Center": 0, "Junction": 10])
```

## Find the nearest station

West and East both serve School. The trip from West takes seven minutes. From East it takes four, whether you go straight to Park or travel via Bridge.

Run `swift run NearestStations` with Pathfinding, enabled by default. Choose the call that fits your question. Each call that takes `fastest` starts a fresh search with the same cost rule.

@Snippet(path: "Graphs/Snippets/NearestStations")

For one trip, read the starting station from the path’s `source`. For a series of requests, `nearest.origin(of:)` advances the shared search until it knows the answer. When stations tie, the search keeps one winning origin.

### Keep tied routes from one station

Both four-minute routes reach School over the same final edge. Keeping both incoming edges at Park lets `saved.allPaths(to:in:)` recover the two alternatives. Ask for `saved.path(to:in:)` when you only need one. Enumerating all tied routes can take exponential time.

For repeated lookups, pair the result with the original graph. `let trips = saved.bound(to: roads)` reads no edges. `trips.pathCount(to: "School")` counts both alternatives and `trips.paths(to: "School").prefix(1)` follows just the first route. Binding retains the graph. Repeat the search after editing the graph or its weights.

Park is three minutes from East and School is four. The example uses `trips.closestVertex(where: stops.contains)` to choose Park, then counts two fastest routes and finds the three edges they use. Select the destination once so the count and the map refer to the same stop even if several stops tie.

Use `trips.shortestDistance(where: stops.contains)` for the travel time alone or `trips.shortestPath(where: stops.contains)` for one trip.

Use `saved.pathCount(to: "School", in: roads)` to count both four-minute routes without building either path. For an acyclic set of predecessors, the count reuses the total at Park each time a route passes through it. Zero-cost cycles can make counting exponential because a path cannot visit the same stop twice. Parallel edges count separately.

To count the fastest routes to School alone, call `roads.shortestPathCount(from: "East", to: "School", using: .backtrackingDijkstra())`. With a configured strategy, pass `fastest.recordingAllPredecessors()` instead. The search finishes the destination’s cost level, including zero-cost ties, then counts from predecessor edges without constructing the trips. The count is zero for an unreachable stop and `nil` for interruption or integer overflow.

The default `shortestPathCount(from:to:)` counts routes with the fewest hops. Only East → Park → School takes two hops, so the count is one. The route via Bridge takes three hops even though it is just as fast.

Check `saved.isComplete` before interpreting a missing route. If a work limit interrupts the search, the result has empty maps. A completed search records `.infinite` for listed vertices it could not reach under the chosen rules.

## Stop after the results you need

If the fastest route crosses a closed bridge, the next usable route might cost more. Yen yields simple paths in nondecreasing cost order. The first request runs Dijkstra. Further requests consider deviations from previously accepted routes. If only ties for the fastest time qualify, use `roads.lazy.allShortestPaths(from:to:weight:)`. It stops when the tied routes run out, even if a slower route avoids the bridge.

Run `swift run LazyResults` with Pathfinding, enabled by default.

@Snippet(path: "Graphs/Snippets/LazyResults")

Use `graph.lazy` when you want to filter or transform results before taking a prefix.
For example, `graph.lazy.allShortestPaths(from: a, to: b).filter(isOpen).prefix(2)`
reconstructs routes until two pass the filter or the search runs out of ties.
The same query through `graph.shortestPathSequence(from: a, to: b)` needs
`.lazy.filter(isOpen)` to avoid building the entire filtered array.

Keep the iterator to resume where you stopped. Calling `makeIterator()` again starts over.
Attach `observing` before `filter` or `map` to see the events for each path, component
or clique the algorithm examines. For all-pairs rows, attach the observer to the repeated strategy.

| Query | One element | Work before the first result |
| --- | --- | --- |
| `allPaths(from:to:using: .yen(weight: .value))` | Next cheapest simple path | Find the cheapest route |
| `lazy.allShortestPaths(from:to:)` or `lazy.allShortestPaths(from:to:weight:)` | One tied route | Finish the optimal level, including zero-cost ties |
| `saved.paths(to:in:)` | One tied route | Follow the saved predecessor chain |
| `lazy.allPairs.shortestDistances(repeating:)` or `lazy.allPairs.shortestPaths(repeating:)` | Costs or a predecessor tree for one source | Run one single-source query |
| `lazy.components.weak()` | One weak component | Index incoming edges and explore the first component |
| `lazy.components.strong()` | One strongly connected component | Run Tarjan until a component closes |
| `readyGenerations()` | One batch of independent tasks | Count incoming edges and process the ready roots |
| `lazy.cliques()` | One maximal clique | Index neighbors and explore the first successful branch |
| `spanningTreeEdges(using:)` | One accepted edge | Prim expands a root. Directed graphs without stored incidence rows first index all edges. Kruskal sorts all edges first. Borůvka scans all edges to choose the cheapest link per component in each round |

Each all-pairs row runs a search from one source. Check `isComplete` on a distance row
or `status` on a path row. The iterator can retain outgoing edges across sources, using
up to O(V + E) space.

`lazy.components.strong()` uses Tarjan and yields each component after the ones it leads to.
On bidirectional graphs the collected `components.strong()` uses Kosaraju and gives the
opposite topological order. Use `components.strong(using: .tarjan())` to collect in Tarjan order.

Component and scheduling queries use Connectivity. Clique enumeration uses Cliques. Prim and Kruskal use Optimization. For an ``AlgorithmResults`` sequence, attaching an observer records only work performed by that iteration.

With the Cliques trait, ask Bron–Kerbosch for teams of at least four
people who all know one another and include member 1. People 4 and 5
each know the first three members but have never met each other. The
search can prune groups that cannot meet the constraints.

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

Each call to `next()` resumes the same search. Use `cliques(using:)` with the same constraints if you need to query the complete collection repeatedly. Similarly, `spanningTreeEdges(using: .prim(weight: cost).startingAt(depot))` restricts the stream to the depot’s component.

Check `status` on a saved row, its bound view or an all-pairs table. A completed search on an empty graph returns a `.complete` table. A budget can leave an `.incomplete` row with usable settled distances. An incomplete all-pairs search discards every row.

A reachable negative cycle gives a row the status `.negativeCycle`. Distance and path lookups return `nil`, even if the algorithm finished. The raw dictionaries can still contain tentative labels. For all-pairs queries a negative cycle in any component invalidates the whole table.

A partial schedule can exist even when a cycle prevents other tasks from running. Use `topologicalGenerations()` before starting work if the whole schedule must be valid. Likewise, a maximal clique can be smaller than the largest clique, and an individual path row cannot certify that other sources have no reachable negative cycle.

## Choose a dispatch point from a saved table

A shuttle can leave the Hub for either stop in one trip. From the Park,
it takes two trips to reach the Pier. No shuttle leaves the Pier.

```swift
import Graphs

let routes = InlineGraph(edges: [("Hub", "Pier"), ("Hub", "Park"), ("Park", "Hub")])
let table = routes.allPairs.shortestPaths(repeating: .bfs())
let reach = table.eccentricities()

precondition(reach.center == ["Hub"] && reach.radius == .finite(1))
precondition(reach["Park"] == .finite(2))
precondition(reach.periphery == ["Pier"] && reach.diameter == .infinite)
```

The center contains the stops with the shortest worst-case trip. The
periphery contains the stops with the longest. Here the Pier cannot reach
the other stops, so its eccentricity is infinite.

`table.eccentricities()` reads the saved distances without repeating any
searches. If you only need eccentricities, the Analysis trait's
`routes.distanceMetrics.eccentricities(using: .bfs())` processes one row at a time
without storing an all-pairs table.

## Keep a separate search for each origin

Create one map outside the request handler and read it inside. The outer map below keeps up to four searches. Each inner map keeps up to eight reconstructed paths.

```swift
import Graphs

let trains = WeightedGraph<String, UInt> {
    ("Center", "Airport", 45)
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let trips = trains.vertexMap { origin in
    trains.search(from: origin, using: .dijkstra(weight: .value))
        .settledPaths().paths().memoized(capacity: 8)
}.memoized(capacity: 4)

let direct = trips["Junction"]["Airport"]
let connection = trips["Center"]["Airport"]
precondition(direct?.vertices == ["Junction", "Airport"])
precondition(connection?.vertices == ["Center", "Junction", "Airport"])
```

Omit the inner cache if destinations rarely repeat. If you only need distances, return `.settledPaths()` from the closure and read `trips[origin][destination]` as a distance. If you need every pair, consider `allPairs.shortestPaths(using:)`. For many different pairs on a stable road network, compare the cost of preprocessing a contraction hierarchy with retaining per-origin searches.

## Find a stop on the way

The closest charger to Home is at Cafe, two minutes away. Stopping there
adds eight minutes to the trip to Office. Park is six minutes from Home
but adds just one minute to the commute.

Keep one search from Home and another from Office on the reversed graph.
For each charger, add the two travel times and subtract the direct trip
time. Skip a charger if either leg is missing. In this example you can
reach Depot from Home, but there is no route from Depot to Office.

Run `swift run RouteQueries` with Pathfinding enabled to compare the
detours. The same example uses a reverse multi-source search to find the
nearest charger for each driver and separate searches to choose a meeting
point that minimizes the longest trip.

@Snippet(path: "Graphs/Snippets/RouteQueries")

## Reuse a structural result

With the Connectivity trait, a saved topological order can drive both a schedule
and a critical path. The estimate puts printing on the critical path,
but the review actually took longer. Changing durations leaves the
dependencies intact, so both queries can use the same order.

```swift
import Graphs

let tasks = WeightedGraph<String, (estimate: Int, actual: Int)> {
    ("Draft", "Print", (5, 3))
    ("Draft", "Review", (2, 6))
    ("Print", "Ship", (1, 1))
    ("Review", "Ship", (1, 1))
}
let order = tasks.topologicalSort(using: .kahn().prioritizing(by: <))
let batches = order.generations(in: tasks)
let planned = order.longestPath(in: tasks, weight: .value { $0.estimate })
let actual = order.longestPath(in: tasks, weight: .value { $0.actual })

precondition(batches == [["Draft"], ["Print", "Review"], ["Ship"]])
precondition(planned?.vertices == ["Draft", "Print", "Ship"])
precondition(actual?.vertices == ["Draft", "Review", "Ship"])
```

Recompute the order if the dependencies change.
DFS and Kahn save the earliest generation of each task, including the original vertex order within a batch. You can ask for the batches repeatedly even if the graph supplies its vertices and outgoing edges only once. Each critical path query still needs to read the edges and their costs.

A saved `PlanarEmbedding` already describes the cyclic order of neighbors. Use `embedding.straightLineDrawing()` to draw that rotation system directly. An inconsistent or nonplanar rotation produces `nil`. If you have only a graph, `graph.planarDrawing(using: .chrobakPayne().embedding(using: .leftRight()))` performs both steps.

With a saved ``StronglyConnectedComponentsResult``, use `components.condensation(in: graph)` to keep the original edges between components. To count links or sum traffic instead, use `components.condensation(in:initialEdgeValue:accumulate:)`. Each call reads the original graph again and reuses the saved groups. Both forms work without the Connectivity trait, including when your own strategy supplied the groups.

## Share work between tasks

Results, ``ContractionHierarchy`` and ``LandmarkIndex`` are `Sendable` when the vertices, edges and costs they hold are. Prepare an index once, then query it from several tasks.

A strategy without closures, such as `TarjanStronglyConnectedComponents` or `HopcroftKarp`, is `Sendable` too, so it can be a stored static property. A strategy with a cost, a rule or a comparison holds your closure and stays in the task that creates it. Such a strategy is a small value that does no work until you run a query. Offer it as a computed property and each task gets its own.

```swift
import Graphs

typealias Roads = WeightedGraph<String, Int>

enum Travel {
    static var fastest: Dijkstra<Roads, Nonnegative<Int>> {
        .dijkstra(weight: .nonnegative(.value))
    }
}

let roads = Roads {
    ("Home", "Office", 12)
    ("Home", "Park", 4)
    ("Park", "Office", 3)
}
async let commute = roads.shortestPath(from: "Home", to: "Office", using: Travel.fastest)
async let lastLeg = roads.shortestPath(from: "Park", to: "Office", using: Travel.fastest)
let (route, leg) = await (commute, lastLeg)
precondition(route?.vertices == ["Home", "Park", "Office"])
precondition(leg?.vertices == ["Park", "Office"])
```

### Give each worker its own working storage

A descriptor index can cross tasks when its descriptors are `Sendable`.
Share the index and allocate a scratch map in each child. Each worker can
then write to the same positions without changing another worker’s entries.

```swift
import Graphs

let roads = InlineGraph(edges: [(0, 1), (1, 2), (0, 3)])
let index = roads.vertexIndex()
let counts = await withTaskGroup(of: Int.self) { group in
    for start in [0, 1] {
        group.addTask {
            var reached = index.map(repeating: 0)
            for visit in roads.search(from: start, using: .bfs()) {
                reached[visit.currentVertex] = 1
            }
            return index.descriptors.sum(of: reached)
        }
    }
    var results: [Int] = []
    for await count in group { results.append(count) }
    return results.sorted()
}
precondition(counts == [2, 4])
```

When the graph belongs to one actor, you can often give workers just a
`snapshot()` of its outgoing incidences or a saved `distanceMap`. The snapshot
uses the original descriptors and leaves separately stored properties behind.

### Keep one owner for a live search

Reading ``SettledPaths`` or ``FlowField`` can advance a search. Assigning a field
to another variable shares the same reverse search, so both variables see the
same progress. Keep the search in one task or on one actor and return the
distance or path to callers. To start independently, create a new search
over a graph that supports repeated reads.

## Know what to discard

- `trips["Center"].invalidate("Airport")` drops one path. The next read reconstructs it from the same predecessors.
- `trips.invalidate("Center")` drops that origin's entire search from the map. The next request starts from scratch.
- `trips.invalidate()` drops every origin. Use it when shared inputs such as a timetable or a captured cost rule change and you cannot isolate the affected origins. Discard any separately retained searches too.
- After editing a value-type graph, build new views and maps from the new value. Clearing a cache cannot replace the graph captured by a closure. If you cache neighbors or costs separately, invalidate those inputs as well as the results that depend on them.

Graph and property map caches evict the least recently used vertex or key at capacity. Omitting capacity allows unbounded growth. Zero disables caching. A property map can cache `nil`. A graph groups the incoming, outgoing and adjacent rows for one vertex together. Limits count entries, so even one retained search can hold a large frontier and many settled vertices. Retaining full paths can take much more space than retaining predecessors alone.

Copies of a memoized graph share storage. Memoized maps and settled searches also share state. Keep them in one execution context and keep the graph, costs and policies stable while querying them. A cache hit skips the underlying reader and its observers.

In a Cartesian product, both `(a, x)` and `(a, y)` can request the outgoing
edges of `a`. A cache on the product stores those pairs separately. If each
factor supplies its rows only once, cache them before forming the product
with `left.memoized().products(with: right.memoized()).cartesian()`. This shares
each row across pairs while it stays in the cache. Vertex and edge listings
still come directly from the factors.

For a graph that supplies a single-pass sequence directly, you can create
the cache before or inside `withTaskCancellation`. If producing an element
cancels the task, the view stops before the next pull and returns no partial
row. The next read resumes the same input, including that element. If you
created the cache first, reads through the original cache still ignore task
cancellation. Incoming edges, outgoing edges and
neighbors have independent positions and count as one vertex for eviction.
When you nest direct row caches, the cache that opened the source keeps the
unfinished input. Clearing only the outer cache leaves that input available.
After invalidation or eviction of the owning entry, the graph must supply a
fresh sequence.

When filtering or ordering a single-pass undirected row, the cache can keep
the original incidences for both directions. If cancellation interrupts a
predicate or comparison, the next query runs it again from the beginning.
Only the input survives that interruption. It counts toward the same vertex
limit as a completed row. After eviction or invalidation, the source must
be able to provide the row again.

For a directed graph, incoming and outgoing edges can come from independent
single-pass sequences. A memoized filter keeps an interrupted input separate
from the opposite row. If you wrap that cache in another memoized view, each
cache has its own vertex limit. The outer view can retry a retained row even
after a different query evicts the vertex from the inner cache. Invalidate
both views when the underlying graph changes.

For a memoized induced subgraph, listing edges and traversing a vertex
share each retained outgoing row.
Reading the first edge can leave a partially read row in the cache.
A later lookup or traversal can continue from that input. Sorting outgoing
edges changes traversal order while the listing keeps the selection order.

### What survives a timetable change?

If a train takes longer but still runs, an arrival index can still describe the
same edges. A saved fastest route may already be wrong. If your filter hides
trains above a duration limit, that same edit can also change the visible graph.

| State you keep | When to refresh it |
| --- | --- |
| Memoized neighbors and costs | Invalidate affected rows and keys before starting a new search. An edge edit can affect rows at both endpoints. |
| Incoming edge index or incidence snapshot | Rebuild for a different visible graph. Recreate a view over a new graph value even if only its properties changed. |
| Saved distances, predecessors and paths | Recompute when a route's inputs change. A cheaper edge outside the old path can change the answer too. |
| Tree index | Rebuild when the rooted structure changes. Refresh any saved aggregates when their input values change. |
| Landmark distances or contraction hierarchy | Rebuild after topology or cost changes. Keep the same vertex and edge identities when reusing saved data. |
| D* Lite or LPA* planner | Apply cost edits through the planner and keep its heuristic consistent. Rebuild for topology changes. |

For example, after a fare change, invalidate the memoized fare first. Then drop
the searches that read it and any paths saved separately. Otherwise a fresh
search can immediately read the old fare.

## See Also

- <doc:PropertiesAndPropertyMaps>
- <doc:ObservingAlgorithms>
- <doc:AlgorithmsCatalog>
- ``SettledPaths``
- ``BoundPaths``
- ``MemoizedGraph``
- ``MemoizedPropertyMap``
