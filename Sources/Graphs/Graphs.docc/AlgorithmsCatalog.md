# Algorithms Catalog

A comprehensive guide to all graph algorithms available in Swift Graphs.

## Overview

The headings below give the SwiftPM trait for each group of examples. Core operations are always available. Pathfinding, Connectivity, Planarity and DerivedGraphs are enabled by default on Swift 6.2 and later. The graph itself may also need a trait, such as GridGraph. See <doc:Architecture> to enable features and <doc:GraphConcepts> to check representation requirements.

The examples use the current checkout. Short excerpts share values from the surrounding text. Key paths such as `\.weight` refer to fields you define in your app. See <doc:PropertiesAndPropertyMaps> to read costs directly from a property key or add a named field.

Print a result to see its answer. `print(graph.connectedComponents())` lists one component per line, such as `App, Core`, and `print(graph.maximumFlow(from: source, to: sink, using: .dinic(capacity: .value)))` lists the edges that carry flow. The text is for reading and can change between versions, so take values from the properties of the result.

For an introduction to choosing a strategy, passing a comparison closure and combining algorithms, see <doc:AlgorithmInterfaces>. For rules shared across searches, including edge filters, work limits and event handlers, see <doc:ObservingAlgorithms>.

Use <doc:LazyQueries> to compare collected results with `graph.lazy` queries.
See <doc:UnderstandingLaziness> for the setup cost of each stream and the
work a prefix can save.

## Shortest Path Algorithms

Unweighted queries are core. Enable Pathfinding for weighted strategies, including Dial and Dijkstra, and for routes through several stops. Grid examples also use GridGraph.

For one destination, start with `shortestPath(from:to:)` or add `weight:` for Dijkstra. Use `using:` to choose or observe a strategy. For many queries, see <doc:ReusingResults> before choosing an all-pairs algorithm.

### Choose an objective and a search lifetime

The following operations use Pathfinding unless marked Core or Routing. Enabling Routing
also enables Pathfinding. Each operation assumes a finite search space.
A cost definition can read a property map, an edge descriptor or an edge value.

| Question | Operation | Requirements |
| --- | --- | --- |
| Which trip uses the fewest legs? | `shortestPath(from:to:using: .bidirectionalBFS())` | Incoming and outgoing edges |
| When will I arrive if I leave now? | `earliestArrival(from:to:using:)` (Routing) | A FIFO timetable including waits |
| What if A* needs too much memory? | `.idaStar(weight:heuristic:)` | Finite graph, nonnegative costs and admissible estimate |
| Which grid cells should a cart visit? | `.jumpPointSearch(blocked:)` | Four or eight unit-cost directions and the GridGraph trait |
| Can a robot cut across open space? | `waypoints(from:to:using:)` | Free movement between visible cell centers and the GridGraph trait |
| How can several agents avoid one another? | `agentSchedules(for:using:)` (Routing) | Discrete time and a step limit for each agent |
| Which path maximizes its minimum capacity? | `.widest(weight:)` | Comparable edge values |
| Which path minimizes its worst leg? | `.minimax(weight:)` | Comparable edge values |
| Which choices trade time for money? | `paretoPaths(from:to:using:)` (Routing) | Additive objectives or a typed cost with a dominance rule |
| Which train should each passenger take next? | `flowField(toward:using:)` (Core with BFS) | Incoming and outgoing edges |
| Which optimal arrivals lead to a goal? | `predecessorSubgraph(to:in:)` (Core with BFS) | Saved optimal predecessors and hashable edges |
| How can many A* queries share preprocessing? | `landmarks(_:weight:)` (Routing) | Incoming and outgoing edges, stable nonnegative costs |
| Which route remains after an edge closes? | `planner(from:to:using:)` (Routing) | Incoming and outgoing edges with stable, hashable descriptors |
| How can I use a feasible answer while searching for a better one? | `pathSolutions(from:to:using:)` (Routing) | An admissible estimate and integer distances for anytime A* |

@Snippet(path: "Graphs/Snippets/RouteStrategies")

#### Choose a route representation

@Snippet(path: "Graphs/Snippets/AdvancedRouting")

Use `.timeDependentDijkstra(departingAt:arrival:)` with `earliestArrival`. For grids, choose `.jumpPointSearch(blocked:)` with `shortestPath` or `.thetaStar(blocked:)` with `waypoints`. For multiple travelers, pass `.conflictBasedSearch(maximumSteps:)` to `agentSchedules`.

Time-dependent Dijkstra works with absolute times. A leg reports its earliest arrival
when the traveler is ready at a given time. Include waiting for the next departure.
Leaving later must never yield an earlier arrival (FIFO). Return `nil` when no
service remains. A missed connection can change which route wins.

IDA* keeps only the current branch and its outgoing iterators. It repeats a
depth-first search with increasing limits on cost plus estimated remaining cost.
It trades repeated visits for a smaller frontier. Use an admissible nonnegative
estimate that is zero at each goal.

IDA* can ask for the same vertex’s outgoing edges several times, even within
one cost limit. If a provider can supply them only once, wrap the graph before
searching.

```swift
let routes = graph.memoized()
let path = routes.shortestPath(from: start, to: goal, using: .idaStar(weight: .unit, heuristic: .uniform(0)))
```

The wrapper stores each requested vertex’s outgoing edges on first access.
This can use O(V + E) extra space. A bounded cache can evict a vertex and
ask the provider for its edges again.

@Snippet(path: "Graphs/Snippets/WarehouseRoutes")

Jump Point Search runs A* over jumps and expands the result into original edges.
Use all four orthogonal directions or all eight directions. Every move costs one.
A diagonal may pass between blocked cells. Theta* instead tests line of sight
during relaxation. Its segments cannot touch blocked corners. The result is a
feasible polyline with no guarantee of globally minimum length.

Both strategies accept a set of blocked cells or a predicate. Use a predicate to read a floor plan directly. Keep the answer stable throughout the query, including for the endpoints.

```swift
let route = floor.shortestPath(from: dock, to: shelf, using: .jumpPointSearch(blocked: isWall))
let turns = floor.waypoints(from: dock, to: shelf, using: .thetaStar(blocked: isWall))
```

Conflict-based search minimizes the sum of final arrival times within
the nonnegative `maximumSteps` limit per agent. A step moves along one edge or waits in place.
Agents stay at their goals and cannot share a vertex or swap across an edge
in one tick. Geometric crossings of distinct edges are allowed. A failed
bounded search leaves open the possibility of a longer solution.
The number of conflict branches can grow exponentially.

To restrict access per traveler, use the zero-based index in the trip list. This rule lets the first traveler use a loading bay only from tick four onward.

```swift
let routes = site.agentSchedules(
    for: trips,
    using: .conflictBasedSearch(maximumSteps: 30)
        .allowingMove { agent, from, to, arrival in
            agent != 0 || to != loadingBay || arrival >= 4
        }
)
```

The planner checks the start as a wait at tick zero. Each wait has equal endpoints, including waits at the goal through `maximumSteps`. The rule also applies during replanning. It may run out of time order, so compute the answer from the arguments. All chained rules must pass.

#### Choose among trade-offs

Widest and minimax optimize a single edge extreme. Both permit signed values.
For additive objectives, pass two or more costs to `.multiObjectiveDijkstra(minimizing: time, fare, emissions)`. Use a common numeric type, such as unsigned integers. Two vectors with the same
values yield one representative route. Each call to `next()` resumes in lexicographic
order. A prefix favors earlier objectives. The number of mutually incomparable labels
can grow exponentially even on a finite graph.

For mixed units, give `.multiObjectiveDijkstra(initial:extending:dominates:)`
a comparable aggregate such as minutes and a floating-point fare. Order labels
so every strictly dominating label comes first. Extending a route must preserve
dominance and never decrease its ordering key. A cycle must leave the cost
unchanged or produce a dominated label. Equal values share a representative.
An extension can return `nil` to exclude an infeasible leg.

#### Reuse a search or its inputs

A flow field runs one reversed multi-source search and reads an incoming tree edge as
the next forward step. The search shares work across lookups without constructing
complete paths. Use a fixed graph, path-independent costs and traversal rules that
make sense in reverse. A destination and an unreachable vertex both have no next
step. Check `distance(from:)` to distinguish them.

For the optimal predecessor subgraph, start from the destination and retain every
recorded arrival leading back to the source. Strictly positive costs give a DAG.
The source remains the root and has no incoming predecessor edges.
Zero-cost cycles elsewhere can retain detours that repeat a vertex. To inspect only simple
routes, use `paths(to:in:)` on the saved result.

ALT uses two Dijkstra maps per landmark, one in each direction. Reuse the index with
the same graph and costs. `index.heuristic(to: goal)` provides a lower bound for
`.aStar(weight:heuristic:)` as well as anytime A*. More landmarks trade storage
and per-visit evaluation time for potentially tighter bounds. Supply specific
vertices or call `landmarks(count:weight:)` to spread landmarks across a vertex
list, starting with its first vertex and prioritizing uncovered components.
Inspect `index.landmarks` to reuse a selection. Fractional distances work when
arithmetic preserves the triangle inequalities. Use scaled integers if rounding
could change the ordering of routes.

The build shares single-pass rows across landmarks and releases them when the
index is ready. Later route queries still need the same graph and costs.
If the graph supplies its edges only once, keep a `memoized()` view and use
that view for both preprocessing and queries.

#### Repair a route or refine its guarantee

Pass `.dStarLite(weight:heuristic:)` or `.lpaStar(weight:heuristic:)` to `planner(from:to:using:)`. Use `setCost(_:for:)` to override a leg and `restoreCost(for:)` to use its original cost again.

D* Lite keeps a reverse search toward a fixed goal. Use `moveStart(to:)` as the
agent advances. Lifelong Planning A* (`.lpaStar`) keeps the start fixed and
supports `moveGoal(to:)`. Both default to zero estimates. An optional heuristic
estimates from the moving start to the vertex for D* Lite, or from the vertex
to the current goal for LPA*. It must stay consistent after every edit and be
zero between identical vertices. Moving an endpoint with a heuristic recomputes
frontier priorities while retaining repaired distances. Changes apply only to
the planner and only in the specified edge direction. Batch overrides before asking
for the next distance or path. Rebuild the planner if the graph topology changes.

Both built-in planners need hashable vertex and edge descriptors and read edges
in both directions. For a graph with a vertex list and only outgoing edges, build
an incoming index once and share it across sessions.

```swift
let stops = InlineGraph(edges: [("Home", "Market"), ("Market", "Office")])
let network = stops.indexingIncomingEdges()
let rider = network.planner(from: "Home", to: "Office", using: .dStarLite(weight: .unit))
let dispatcher = network.planner(from: "Home", to: "Office", using: .lpaStar(weight: .unit))
rider.moveStart(to: "Market")
dispatcher.moveGoal(to: "Market")
// The rider has one leg left to Office. The dispatcher sees one leg from Home.
```

Indexing scans the outgoing rows. If each row is available only once, use
`memoized().indexingIncomingEdges()` so both sessions can still read it.
The index takes expected O(V + E) time and space to build.

On a graph that already provides both directions, pass it directly. When the graph can
supply each row only once, the planner retains the rows it visits for later
repairs and endpoint moves. This can take O(V + E) additional space. Cost
overrides use the original edge descriptors and leave the stored rows intact.
If cancellation interrupts an endpoint lookup during an edit, the planner
keeps the edit. The next query may need to rebuild the search to apply it.

For floating-point distances, both planners use a zero heuristic. LPA* still
repairs forward. D* Lite repairs routes incrementally while all examined costs
and partial sums fit exactly. If rounding could change the ordering of routes,
the session switches to forward Dijkstra searches. Repeated queries reuse the
last completed result, even when no route exists. Moving the start or editing
costs can require a fresh search. Use scaled integers for predictable
incremental repair.
Use the planner from one execution context and keep observation callbacks read-only.

For a sequence of increasingly accurate solutions, pass `.anytimeAStar(weight:heuristic:initialInflation:)` or `.araStar(weight:heuristic:initialInflation:)` to `pathSolutions`. Both use an integer inflation factor of at least 1. The default is 3.

Anytime weighted A* starts with an integer heuristic multiplier. Keep the iterator to
resume the same frontier. Each later result improves the cost or confirms optimality.
For a nonnegative estimate that never exceeds the remaining cost and is zero at the
goal, `bound` limits the ratio to the optimum. The algorithm reopens a vertex when
a cheaper arrival appears. The final proof can repeat the last route. Use distances
wide enough for the accumulated cost. Overflowing routes are skipped.

Anytime Repairing A* (`.araStar`) requires a consistent estimate. It saves
improvements to expanded vertices for the next refinement pass. This avoids
expanding a vertex twice in the same inflated pass. Both strategies reuse the
frontier and stop work between requests for another solution.

#### Combine heuristic estimates

For two lower bounds on the same remaining cost, use the larger estimate at each vertex. Both estimates must use the same graph, goal and cost units.

```swift
let estimate = landmarks.heuristic(to: goal).maximum(with: geometry)
let route = roads.shortestPath(from: start, to: goal, using: .aStar(weight: time, heuristic: estimate))
```

The maximum of two admissible estimates remains admissible. If both are consistent, their maximum is consistent too.

### Nonnegative weights

Dijkstra, uniform cost search, A*, Yen and contraction hierarchies can return a wrong route when a weight is negative. They accept only a ``NonnegativeWeight``, so the compiler rejects a plain `Int` or `Double`. Unsigned integers work as they are. Mark any other weight with `.nonnegative(…)`:

```swift
graph.shortestPath(from: a, to: b, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
graph.shortestPath(from: a, to: b, using: .bellmanFord(weight: .property(\.weight)))  // Accepts negative weights
```

The mark is your promise that no weight is negative. It checks each weight that the search reads, and a negative one stops the program. A search that reaches its goal first does not read the remaining weights, so a broken promise can still give a wrong route. To check every weight, store ``Nonnegative`` values on the edges. They need no mark:

```swift
enum Toll: EdgeProperty { static let defaultValue = Nonnegative(0.0) }
```

Either way, distances keep the original type. Choose an integer type wide enough for a whole route. For example, two `UInt8` fares of 200 each fit individually, but their sum does not. Dijkstra skips that detour. If no representable route remains, a distance lookup can return `nil`. Use `.value { UInt($0) }` to widen a keyed graph’s unsigned fares before the search.

### Unweighted routes and distances

Use `shortestPath(from:to:)` to return the route with the fewest edges. Its vertices include both endpoints. The path from a vertex to itself has one vertex and no edges. An unreachable goal returns `nil`. Use `until:` to stop at the nearest vertex that satisfies a condition. Both calls support a configured `.bfs()` and require no optional traits.

```swift
let route = graph.shortestPath(from: start, to: goal)
let detour = graph.shortestPath(from: start, until: isStation, using: .bfs().allowingTraversal { _, to in to != closed })
```


Like `shortestPath`, `shortestDistance` counts edges by default, even on a weighted graph. Pass `weight: .value` to minimize the sum of stored nonnegative costs.

```swift
let steps = graph.shortestDistance(from: start, to: goal)
```

The breadth-first search stops when it discovers the goal. It returns zero when the start and goal are the same vertex and `nil` when the goal is unreachable. Use `shortestDistances(from:)` when you need distances to every reachable vertex. For configured searches, use `shortestDistance(from:to:using:)` and `shortestDistances(from:using:)` with `.bfs()`. An unbounded, unobserved BFS with an endpoint-only policy stops at discovery. With a budget or a contextual policy, BFS tests the goal as it leaves the queue. An observer receives the complete visit first.

When a step depends only on its endpoints, pass the rule directly to BFS. On a grid, the vertex map records both which cells have been reached and how far away they are.

```swift
var distances = grid.vertexMap(repeating: Int?.none)
grid.shortestDistances(
    from: summit,
    storingIn: &distances,
    using: .bfs().allowingTraversal { from, to in elevation(from) - elevation(to) <= 1 }
)
```

The one-argument form of `allowingTraversal` also provides the edge and the current search snapshot. Both forms evaluate chained rules in order and stop at the first rejection.

### Nearest sources and tied routes

Which station is closest to School? The answer depends on what each edge costs. West offers a direct trip for two dollars. East gets you there in four minutes for three dollars.

```swift
import Graphs

struct Trip {
    let minutes: UInt
    let fare: UInt
}

let lines = WeightedGraph<String, Trip> {
    ("West", "School", Trip(minutes: 7, fare: 2))
    ("East", "Park", Trip(minutes: 3, fare: 3))
    ("Park", "School", Trip(minutes: 1, fare: 0))
}

let stations = ["West", "East"]
let fastest = lines.search(fromAnyOf: stations, using: .dijkstra(weight: .value(\.minutes))).settledPaths()
let cheapest = lines.search(fromAnyOf: stations, using: .uniformCostSearch(weight: .value(\.fare))).settledPaths()

precondition(fastest.origin(of: "School") == "East")
precondition(fastest.distance(to: "School") == 4)
precondition(cheapest.origin(of: "School") == "West")
precondition(cheapest.distance(to: "School") == 2)
```

Both strategies minimize the sum of the weights you choose. Switching the field changes the winning station. Uniform-cost search skips reading weights for edges into already settled vertices.

Each call reads the starting vertices independently. If the sources come from a single-pass iterator, save them in an array before running multiple queries. To reuse a single search across many destinations, keep its settled paths.

Start BFS, Dijkstra, uniform-cost search, Dial or 0–1 BFS with `search(fromAnyOf:using:)` to put every distinct station at distance zero. Each visit records one winning `origin`. When several stations tie, the first route that established the winning distance is kept.

For a single destination, `shortestPath(fromAnyOf:to:)` counts edges and `shortestPath(fromAnyOf:to:weight:)` minimizes a cost. For the fewest hops, use `shortestDistance(fromAnyOf:to:)`. For the travel time alone, use `shortestDistance(fromAnyOf:to:weight:)`. Pass `using:` to choose another strategy. The hop count is final on first discovery. Weighted searches wait until the destination settles. Neither needs the destination’s outgoing edges. Attaching an observer includes the complete visit to the destination.

When any open stop will do, use `shortestPath(fromAnyOf:until:)` for the fewest hops or add `weight:` to minimize travel time. The predicate sees each settled vertex once, even when several stations reach the same junction. A matching station itself costs zero. For just the cost, use `shortestDistance(fromAnyOf:until:weight:)`. Both queries accept `using:` to choose a strategy.

For many destinations, read `origin(of:)` on the settled paths to identify the starting station without reconstructing the route. Pass an initially empty map by reference to `shortestDistances(fromAnyOf:storingIn:using:)` to check whether the search finished. If it returns `false`, the recorded costs are final, but a missing destination might still be reachable.

See <doc:ReusingResults#Find-the-nearest-station> for a runnable example comparing the fastest routes with the fewest-hop route.

To reach either Park or Bridge from East in the fewest hops, pass a predicate. Both stops are one hop away, so the result includes both direct routes. Pass `weight: .value` to minimize travel time instead.

```swift
let trips = roads.allShortestPaths(from: "East", until: { $0 == "Park" || $0 == "Bridge" })
```

A BFS rule can inspect `candidate.context.origin`. For example, only trips from the second station may use a shuttle. Even when both stations reach the same junction, the trip from the second station can still take the shuttle. BFS keeps one discovery per station and vertex for snapshot rules. Each discovery and expansion counts towards the budget and can emit events. The search yields each vertex once. Use `settledPaths()` to follow the winning route through junctions reached by several stations. Endpoint rules and `withinHops` alone use a shared discovery table.

For every cheapest route from **one** station, apply `recordingAllPredecessors()` to Dijkstra. This preserves the configured traversal rules and cost limit. The search finishes the entire cheapest distance level because a zero-cost edge can add a route after the destination settles. An expansion budget that interrupts this level produces an empty result. Routes are vertex-simple, and parallel edges count separately.

When several destinations matter, pass the same strategy to `shortestPaths(from:using:)`. The ordinary result keeps one predecessor per reached vertex. With `recordingAllPredecessors()`, a ``ShortestPathsWithAllPredecessors`` result keeps an array of incoming edges per reached vertex except the source. It stores O(V + E) data and creates paths only when you request them.

```swift
let saved = roads.shortestPaths(from: "East", using: .dijkstra(weight: .value).recordingAllPredecessors())
let arrivals = saved.predecessors["Park", default: []]
let trip = saved.path(to: "School", in: roads)
let alternatives = saved.allPaths(to: "School", in: roads)
```

To find a stop, use `saved.closestVertex(where:)` for its name or `saved.shortestDistance(where:)` for the cost. For one route, `saved.shortestPath(where:in:)` follows the first saved predecessor at each step. If two stops are equally close, either can win. To list every cheapest route to the same stop, use the destination of the path you received.

```swift
let stops: Set = ["Park", "School"]
if let trip = saved.shortestPath(where: stops.contains, in: roads) {
    for route in saved.paths(to: trip.destination, in: roads) {
        print(route.vertices)
    }
}
```

For a single destination, `allShortestPaths(from:to:)` collects every route with the fewest hops. Pass `weight:` to minimize cost. When you need only a few alternatives, use the same arguments on `roads.lazy`.

```swift
let fewestHops = roads.lazy.allShortestPaths(from: "East", to: "School")
let fastest = roads.lazy.allShortestPaths(from: "East", to: "School", weight: .value)
let firstThree = Array(fastest.prefix(3))
```

Each iterator starts a search on its first request. The search finishes the optimal level, then reconstructs only the requested routes. To apply traversal rules or a budget, pass the configured strategy to `lazy.allShortestPaths(from:to:using:)` with `recordingAllPredecessors()`.

To inspect the alternatives together, call `saved.predecessorSubgraph(to: "Park", in: roads)`.
For hashable edge descriptors, built-in searches keep the vertex listing and any
single-pass outgoing rows for these views. You can query another destination
without rerunning the search. On an induced subgraph, sorting outgoing edges
changes traversal order. The original edge listing survives even if you run
another search on the saved view. A zero-cost cycle can appear in the view even
though each individual route visits a vertex at most once.

Keep the original graph unchanged. The first predecessor chain gives one path. To find all routes, the result follows every optimal incoming edge and skips vertices already on that branch. This matters when zero-cost edges form a cycle. Enumerating all paths can take exponential time.

An interrupted search has `isComplete == false` and empty maps. A completed search reports `.infinite` for listed vertices it could not reach under the chosen traversal rules and cost limit.

BFS, uniform-cost search, Dial and 0–1 BFS also support `recordingAllPredecessors()`. Tied routes can be numerous. To count the routes with the fewest hops, BFS adds counts from the previous level without building the paths.

```swift
let trips = routes.allShortestPaths(from: depot, to: school)
let count = routes.shortestPathCount(from: depot, to: school, using: .bfs())
```

If you already have a configured breadth-first search, call `search.shortestPathCount(from: depot, to: school, in: routes)` for one destination. For several destinations, run `search.recordingAllPredecessors().shortestPaths(from: depot, in: routes)` once and use `pathCount(to:in:)` on the saved result.

To enumerate tied routes with a configured BFS, use `.bfs().withinHops(3).recordingAllPredecessors()` with `allShortestPaths` or `lazy.allShortestPaths`. Attach observers after `recordingAllPredecessors()`. For a count alone, pass `.bfs().withinHops(3)` directly to `shortestPathCount`.

BFS combines all routes that reach a vertex at the same depth. If the count at the destination exceeds the requested integer range, the result is `nil`. Overflow on a branch that contributes no shortest path to the destination has no effect.

Use endpoint rules such as `allowing` or `excluding`, a `withinHops` limit, or `filterEdges` on the graph. The single-candidate form of `allowingTraversal` returns a ``ContextualBreadthFirstSearch``. It keeps one predecessor per vertex and origin, so `shortestPathCount` and `recordingAllPredecessors()` are unavailable.

Suppose a route must visit the station before reaching the school. Two paths might meet at the same junction, and only one has visited the station. Use `expanded(initialState:transition:)` to track whether the route has visited the station. Then ordinary BFS can keep both arrivals distinct and count every shortest route.

Choose a count type large enough for intermediate levels. A result of zero means the school is unreachable. A search budget that prevents finishing the preceding level produces `nil`.

### Routes through several stops

**Best for:** Delivery rounds, sightseeing, collecting every key in a maze

```swift
let round = streets.shortestRoute(from: "Depot", to: "Depot", visiting: customers, weight: .value)
let hike = maze.shortestRoute(from: start, visiting: keys)  // fewest steps, ends at any key
let best = streets.shortestRoute(from: "Depot", to: "Depot", visiting: customers, using: .heldKarp(weight: .value))
```

The stops can come in any order, and the route picks one that keeps the cost low. This is the travelling salesman problem (TSP), except that the route can also end away from its start. Leave out `to:` to end at whichever stop is best. The ``StopRoute`` holds the stops in visiting order, the whole path and its cost. If the order is fixed, join the shortest paths between the stops instead.

@Snippet(path: "Graphs/Snippets/DeliveryRound")

| Strategy | Stops | Result |
| --- | --- | --- |
| `.heldKarp(weight:)` | Up to 16 | The best order |
| `.twoOpt(weight:)` | A few hundred | A good order. `isOptimal` is `false`. |

Without a strategy, `shortestRoute` uses ``HeldKarp`` for up to 12 stops and ``TwoOpt`` for more. Both measure the way between the stops with Dijkstra’s algorithm, or with any search that you pass, such as `.heldKarp(using: .bfs())`. To plug in your own way to order the stops, conform to ``StopRouteAlgorithm``.

``TwoOpt`` starts from a nearest neighbor order. It reverses sections of the route (2-opt) and moves up to three consecutive stops (Or-opt) while that makes the route cheaper. Change that number with ``TwoOpt/relocatingStops(upTo:)``.

In a test on a map with 2,000 places and 8 to 16 stops, 2-opt found the best order in 87 of 90 round trips. The worst one cost 1.6% more.

- **Time:** One search per stop, which ends once it has reached the other stops, plus the choice of the order. Held–Karp is O(2ᵏ · k²) for k stops.
- **Returns:** `nil` if no order reaches every stop and the destination. Both strategies are certain about this if the search has no limit.
- **Limited legs:** To charge a car at every stop, pass a search such as `.dijkstra(weight: .value).withinCost(range)`. ``HeldKarp`` still finds a route whenever there is one. ``TwoOpt`` finds most of them.
- **Narrow costs:** Orders whose cost does not fit the weight type are skipped. ``HeldKarp`` still finds the best one that fits. ``TwoOpt`` returns `nil` if the order it settles on does not fit, so choose a type wide enough for a whole route.
- **Endless graphs:** A search for a stop that cannot be reached never ends. Limit the graph first.

### Small integer costs

For costs of zero or one, `.zeroOneBFS()` uses a deque. For costs in `0...maximumEdgeWeight`, `.dial(maximumEdgeWeight:)` uses a circular array of buckets. Keep the bound small because Dial allocates one bucket for each possible cost.

With stored `BinaryInteger` costs, both strategies return `Int` distances even when the graph stores a narrower type such as `UInt8`. Every distance must fit in `Int`.

For edge labels or records, pass a ``CostDefinition`` returning `Int` with `weight:`. The road network below has two routes from West to East. Counting tolls selects the free route through the park. Minimizing minutes selects the direct toll road. Dial’s bound applies to each road, so a four-minute bound allows a six-minute route.

Both strategies support lazy visits, resumable paths, goal queries and complete trees. Use `settledPaths()` to share a search between destinations.

@Snippet(path: "Graphs/Snippets/BoundedCosts")

### Signed route costs

Bellman–Ford and SPFA accept `shortestDistance(from:until:using:)`, `shortestPath(from:until:using:)` and `shortestDistances(from:using:)`. Each completes the single-source search before choosing the cheapest matching destination. A reachable negative cycle invalidates the result.

With the Connectivity trait, use `.dag()` when each edge stores a numeric cost. For a label or record, pass a cost reader to `.dag(weight:)`. Both forms accept negative costs.

A transfer at stop 1 earns a credit of five after an initial fare of three. The two-leg trip costs −2 in total. The direct trip costs one. Both queries use the same signed fare. The choice of query determines whether to minimize or maximize the total.

```swift
import Graphs

struct Leg {
    let fare: Int
}

let trips = WeightedGraph<Int, Leg> {
    (0, 1, Leg(fare: 3))
    (1, 2, Leg(fare: -5))
    (0, 2, Leg(fare: 1))
}

let cheapest = trips.shortestPath(from: 0, to: 2, using: .dag(weight: .value(\.fare)))
let dearest = trips.longestPath(from: 0, to: 2, using: .dag(weight: .value(\.fare)))
precondition(cheapest?.vertices == [0, 1, 2])
precondition(dearest?.vertices == [0, 2])
precondition(trips.pathCount(from: 0, to: 2) == 2)
```

All three operations return `nil` for a cycle on a route between the endpoints. Cycles on branches that cannot reach the destination have no effect. If no route exists, the path queries return `nil` and the count is zero.

For a distance map, pass `.dag()` to a graph that conforms to ``TopologicallyOrderedGraph``. If the compiler asks for a topological order, call `acyclicView()` on the graph first. Use the resulting view for both returned and caller-owned maps. Each source can reuse the same order.

```swift
if let ordered = trips.acyclicView() {
    let fromStart = ordered.shortestDistances(from: 0, using: .dag(weight: .value(\.fare)))
    let fromTransfer = ordered.shortestDistances(from: 1, using: .dag(weight: .value(\.fare)))
    precondition(fromStart[2] == -2 && fromTransfer[2] == -5)
}
```

Adding a loop at a separate stop would leave the route from 0 to 2 unchanged, but `acyclicView()` would return `nil`. Use `topologicalSort()` to inspect a cycle. See <doc:DirectedAcyclicGraphs> for the requirements on vertex lists and repeated reads.

### Distances from one source

Use `shortestDistances(from:using:)` to compute costs to all reachable vertices. BFS counts edges. Dial accepts integer weights in a small range, and Dijkstra accepts any ``NonnegativeWeight``. For Dijkstra, the cost alone is enough: `shortestDistances(from: depot, weight: cost)`.

```swift
let stops = routes.shortestDistances(from: depot, using: .bfs())
let minutes = routes.shortestDistances(from: depot, using: .dial(maximumEdgeWeight: 15, weight: travelTime))
let sameMinutes = routes.shortestDistances(from: depot, using: .dijkstra(weight: .nonnegative(travelTime)))
```

Here, `travelTime` is a ``CostDefinition`` returning an `Int` in `0...15`. The dictionary includes the source at zero. Pass an initially nil vertex map with `storingIn: &distances` to read results from `distances` after the call. Custom distance strategies conform to ``ShortestDistancesAlgorithm``. For a custom search whose visits conform to ``BreadthFirstVisit``, use `graph.search(from: start, using: strategy).recordDepths(in: &distances)`.

On a graph with a vertex list, use `shortestPaths` when you also need the routes. BFS, Dijkstra and Dial save predecessor edges. A listed but unreachable vertex has infinite distance. A missing vertex has no entry.

```swift
let fewestRides = routes.shortestPaths(from: depot)
let stations = fewestRides.path(to: school, in: routes)?.vertices
let saved = routes.shortestPaths(from: depot, weight: .nonnegative(travelTime))
let route = saved.path(to: school, in: routes)
```

A saved all-pairs table can supply a single-source tree. Read as many rows as needed while the original graph stays unchanged. A missing row returns `nil`.

```swift
let table = routes.shortestPathsForAllPairs()
let trips = table.shortestPaths(from: depot)
let stop = trips?.closestVertex(where: isStation)
let tree = trips?.bound(to: routes).tree()
```

The default counts hops with one BFS per source, even on a weighted graph. For a different cost, pass `weight:` or choose a single-source strategy with `repeating:`. Reusing the table avoids repeating those searches.

For one source at a time, `routes.lazy.shortestDistancesForAllPairs()` yields sparse hop counts and `routes.lazy.shortestPathsForAllPairs()` also keeps predecessors. Both defer mapping and filtering until you request a result.

Use `shortestPaths(using:)` with an all-pairs algorithm such as Floyd–Warshall or Johnson.
If you select a single-source search after `using:`, append `.allPairs()` to adapt it.
For example, `routes.shortestPathsForAllPairs(using: .bfs().allPairs())` builds the same
hop-count table as `routes.shortestPathsForAllPairs(repeating: .bfs())`.

### Dijkstra's Algorithm

**Best for:** Single-source shortest paths with non-negative edge weights

```swift
let path = graph.shortestPath(
    from: source,
    to: destination,
    using: .dijkstra(weight: .nonnegative(.property(\.weight)))
)
```

**Characteristics:**
- **Time Complexity:** O((V + E) log V) with binary heap
- **Space Complexity:** O(V)
- **Requirements:** Non-negative edge weights
- **Optimal:** Yes, for non-negative weights

**Use when:**
- Edge weights are non-negative
- Need optimal solution
- Graph is moderately sized
- Most common choice for weighted shortest paths

### Bidirectional Dijkstra

For a single pair on a graph with incoming and outgoing edges, try `.bidirectionalDijkstra(weight: cost)`. The two searches start at opposite endpoints and combine their partial routes. Supply nonnegative costs. If combining floating-point costs could change the result through rounding, the forward search continues to the destination so costs add up in travel order. It examines only vertices that can still be on the shortest route. For the fewest edges, use `.bidirectionalBFS()`.

If you have only outgoing edges, `.bfs()` and `.dijkstra(weight:)` can start immediately. For several destinations from the same source, reuse a forward search. To search from both ends across many pairs, you can build one incoming index over a finite vertex list.

```swift
let next = [0: [1, 2], 1: [2]]
let routes = LazyIncidenceGraph { (stop: Int) in next[stop, default: []] }
let indexed = routes.withVertices(0...2).memoized().indexingIncomingEdges()
let fewestLegs = indexed.shortestPath(from: 0, to: 2, using: .bidirectionalBFS())
let fastest = indexed.shortestPath(
    from: 0, to: 2,
    using: .bidirectionalDijkstra(weight: .edge { edge -> UInt in
        edge.source == 0 && edge.destination == 2 ? 10 : 2
    })
)
```

The direct ride takes ten minutes. The two legs through stop 1 take four minutes together. The first query chooses the direct ride and the second chooses the connection.

Building the index scans every outgoing row and stores incoming edges. The search still reads outgoing edges from the base. Use `memoized()` **before** indexing if producing a row is expensive or the row can only be read once. For cheap, repeatable rows, you can omit it. Rebuild the index when the network changes.

### A\* Search

**Best for:** Pathfinding with heuristic information

```swift
let path = graph.shortestPath(
    from: start,
    to: goal,
    using: .aStar(
        weight: .nonnegative(.property(\.weight)),
        heuristic: .euclideanDistance(to: goal, of: \.coordinate)  // Your own SIMD2<Double> property
    )
)
```

**Characteristics:**
- **Time complexity with a consistent heuristic** is O((V + E) log(E + 2)). Each vertex is expanded at most once.
- **Space complexity with a consistent heuristic** is O(V + E), including queued entries for earlier cost estimates.
- **Requirements:** Non-negative weights, admissible heuristic
- **Optimal:** Yes, with admissible heuristic

An admissible heuristic can be inconsistent across an edge. In that case A* reopens a previously expanded vertex when it finds a cheaper route, and the same vertex can appear again in the search sequence.

**Built-in heuristics:**
- `.manhattanDistance(to: goal)` counts horizontal and vertical steps as a `UInt`. Pair it with `.unit` on a four-neighbor grid as in <doc:Recipes>.
- `.euclideanDistance(to: goal)` gives the straight-line distance between grid cells as a `Double`. Use it when each move costs at least its geometric length.
- `.euclideanDistance(to:of:)` and `.manhattanDistance(to:of:)` read floating-point SIMD coordinates from vertex properties.
- `.distance(to:using:)` - Any ``DistanceAlgorithm``
- `.init { vertex, graph in ... }` - Your own estimate

For coordinates supplied by a closure, pass `.manhattan(coordinates)` or `.euclidean(coordinates)` to `.distance(to:using:)`. The `calculateTotalCost:` overload of `.aStar(weight:heuristic:calculateTotalCost:)` combines the distance traveled and the estimate into a comparable queue priority. The usual optimality guarantee depends on the ordering induced by their sum.

**Use when:**
- Spatial/geometric graphs
- Have good distance estimate to goal
- Want faster than Dijkstra
- Common in game pathfinding

### Bellman-Ford Algorithm

**Best for:** Graphs with negative edge weights

```swift
let path = graph.shortestPath(
    from: source,
    to: destination,
    using: .bellmanFord(weight: .property(\.weight))
)
```

**Characteristics:**
- **Time Complexity:** O(V × E)
- **Space Complexity:** O(V + E)
- **Requirements:** None (handles negative weights)
- **Detects:** Negative cycles
- **Optimal:** Yes

**Use when:**
- Graph has negative edge weights
- Need to detect negative cycles
- Graph is not too large
- Only algorithm that handles negative weights

### SPFA (Shortest Path Faster Algorithm)

**Best for:** Graphs with negative edge weights, faster than Bellman-Ford on average

```swift
let result = graph.shortestPaths(
    from: source,
    using: .spfa(weight: .property(\.weight))
)

// Reconstruct routes from the saved source without running the search again.
if let path = result.path(to: destination, in: graph) {
    print(path.vertices)
}

// Check for negative cycles
if result.hasNegativeCycle {
    print("Negative cycle detected!")
}
```

**Characteristics:**
- **Time Complexity:** O(V × E) worst case, O(E) average case
- **Space Complexity:** O(V)
- **Requirements:** None (handles negative weights)
- **Detects:** Negative cycles
- **Optimal:** Yes

**Use when:**
- Graph has negative edge weights
- Want faster average performance than Bellman-Ford
- Need single-source shortest paths to all vertices
- Need negative cycle detection

#### Negative cycles and rounding

A road that climbs 2.7 and descends 2.7 on the way back costs nothing, but `2.4 + 2.7 - 2.7`
rounds to less than `2.4`. Bellman-Ford, SPFA, Johnson and Floyd-Warshall add up such a cycle
again without rounding, and report it only if its cost is below zero.

The weights count as they are stored. `0.3` is stored slightly below 0.3, so a cycle that costs
`0.3 - 0.1 - 0.2` is negative. If cycles like that one must cost nothing, use whole numbers,
such as millimeters or cents. A cycle that saves less than the distances can express may go
unreported.

### Floyd-Warshall Algorithm

**Best for:** All-pairs shortest paths, dense graphs

```swift
let allPaths = graph.shortestPathsForAllPairs(
    using: .floydWarshall(weight: .property(\.weight))
)
```

**Characteristics:**
- **Time Complexity:** O(E + V³), plus O(VA) per corrected row for A distinct ordered endpoint pairs
- **Space Complexity:** O(V²)
- **Negative cycles:** A negative cycle anywhere in the graph returns an empty table with `status == .negativeCycle`.
- **Computes:** Shortest paths between all pairs
- **Optimal:** Yes

**Use when:**
- Need paths between all vertex pairs
- Graph is small (< 500 vertices)
- Dense graphs
- Can afford O(V³) time

Floating-point sums can change when two subpaths are grouped. At the end, Floyd-Warshall adds up the cost of each route again in travel order, then takes cheaper edges until none is left. If that does not settle a row, it runs Bellman-Ford for that source using the captured edges. A final `distanceUpdated` event reports each corrected cost, which may increase or decrease.

For row-by-row processing, `lazy.shortestPathsForAllPairs(repeating:)` runs one search per requested source. Check `row.status` before using its distances. A search that detects a reachable negative cycle can finish with `isComplete == true`. Other sources may still have valid routes.

```swift
let roads = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (1, 0, -2), (2, 3, 2)])
for row in roads.lazy.shortestPathsForAllPairs(repeating: .bellmanFord(weight: .value)) {
    guard row.status == .complete else { continue }
    if let cost = row.distance(to: 3) { print(cost) } // Sources 2 and 3 print 2 and 0.
}
```

If you only need costs, `lazy.shortestDistancesForAllPairs(repeating:)` omits predecessor storage. Check `row.isComplete` before treating missing destinations as unreachable. It returns `false` for both an interrupted search and a reachable negative cycle.

Each ``DistanceRow`` is a read-only property map. To compare delivery zones
for two depots, list them first and request just those two rows. Grouping
stops by hop count uses the saved distances. On a complete row, the `nil`
group contains the listed stops that the depot cannot reach.

To choose a pickup point, use `closestVertex(where:)` for the stop or
`shortestDistance(where:)` for its cost. Each query scans the saved labels
once. Either stop can win a tie. On an incomplete row, a closer stop may
still be missing.

```swift
import Graphs

let roads = InlineGraph(vertices: ["Depot", "Pier", "Island"], edges: [
    ("Depot", "East"), ("Depot", "West"), ("West", "Park"), ("Pier", "Park")
])
let stops = ["West", "Park", "Island", "East"]
let rows = Array(roads.lazy.shortestDistancesForAllPairs(repeating: .bfs()).prefix(2))
precondition(rows.allSatisfy { $0.isComplete })

let zones = stops.grouped(by: rows[0])
precondition(zones[1] == ["West", "East"])
precondition(zones[nil] == ["Island"])
precondition(rows[0]["Park"] == 2)
precondition(rows[1]["Park"] == 1)

let pickupPoints: Set = ["East", "Park", "Island"]
precondition(rows[0].closestVertex(where: pickupPoints.contains) == "East")
precondition(rows[1].shortestDistance(where: pickupPoints.contains) == 1)
```

### Johnson's Algorithm

**Best for:** All-pairs shortest paths in sparse graphs

```swift
let allPaths = graph.shortestPathsForAllPairs(
    using: .johnson(weight: .property(\.weight))
)
```

**Characteristics:**
- **Time Complexity:** O(V² + VE log(E + 1))
- **Space Complexity:** O(V² + E)
- **Negative cycles:** A negative cycle anywhere in the graph returns an empty table with `status == .negativeCycle`.
- **Uses:** Bellman-Ford + Dijkstra internally
- **Optimal:** Yes

**Use when:**
- Need all-pairs shortest paths
- Graph is sparse (E << V²)
- Faster than Floyd-Warshall for sparse graphs

Johnson reads each outgoing row and each incidence weight once. It emits
`vertexExamined` and `edgeExamined` as it reads them. A negative cycle
produces `negativeCycleDetected` and an empty table with `status == .negativeCycle`. Otherwise, each
reduced cost that fits in the weight type produces `edgeReweighted`.
Wider integer costs remain available to the search. Each source row then
has a `dijkstraStarted` and a `dijkstraCompleted` event.

Johnson uses the potentials to order the queue and adds original weights
in travel order. If floating-point rounding lets a cheaper path reach an
already settled vertex, Johnson recomputes that source with Bellman-Ford
over the captured edges. This adds O(VE) time per affected source.

### Yen's K-Shortest Paths

**Best for:** Finding multiple paths between vertices

```swift
let paths = graph.kShortestPaths(
    from: source,
    to: destination,
    k: 5,
    using: .yen(weight: .nonnegative(.property(\.weight)))
)
```

**Characteristics:**
- **Time Complexity:** O(k × V × (E + V log V))
- **Space Complexity:** O(V + E)
- **Finds:** K shortest loop-free paths
- **Ordered:** By increasing length

**Use when:**
- Need alternative routes
- Route planning with alternatives
- Network resilience analysis

To consume simple paths in cost order without choosing a count up front, pass `.yen(weight: cost)` to `allPaths(from:to:using:)` and stop iterating when you have enough alternatives.

When the endpoints coincide, Yen returns no ranked alternatives through either `kShortestPaths` or `allPaths`. Passing the same `Yen` strategy to `shortestPath(from:to:using:)` returns the zero-cost path containing just the source.

### Contraction Hierarchy

**Best for:** Very fast repeated shortest-path queries on large static graphs

```swift
// One-time preprocessing — build the hierarchy
let ch = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)))

// Many fast queries reuse the same preprocessed hierarchy
let path1 = ch.shortestPath(from: a, to: b)
let path2 = ch.shortestPath(from: c, to: d)

// Alternatively, use a rank table prepared in advance. Lower ranks go first.
let ch2 = graph.contractionHierarchy(
    weight: .nonnegative(.property(\.weight)),
    vertexRank: { rank[$0, default: 0] }
)
```

A timetable that lists every stop and the departures from each stop is enough. Preparation builds the incoming index from those departures.

```swift
let departures = LazyIncidenceGraph { (stop: Int) in
    stop < 3 ? [stop + 1] : []
}.withVertices(0...4)
let routes = departures.contractionHierarchy(weight: .unit)
let trip = routes.shortestPath(from: 0, to: 3)       // 0 → 1 → 2 → 3
let back = routes.shortestDistance(from: 3, to: 0)  // nil
```

The graph method calls `ContractionHierarchy.prepare(graph:weight:vertexRank:)`. Preparation reads the vertex list and each outgoing row once. It evaluates the cost of each non-loop incidence once and retains the original edges for path reconstruction. Queries use that data, so rebuild after changing edges or costs.

With floating-point weights, preparation checks whether sums along simple paths are exact in any order. If the graph-wide check is inconclusive, preparation checks each weakly connected component separately. Only queries starting in a component where costs may round run forward Dijkstra over the captured original edges. This preserves travel-order rounding and can visit more vertices than an upward search.

When the vertex and distance types are codable, save `ch.snapshot()` to preserve the contraction order and shortcuts. To recover the original edges, `ContractionHierarchy.restore(from:graph:weight:)` needs a fresh pass over the same graph with matching descriptors and costs. Restoration checks that the levels form a complete contraction order. Each shortcut must pass through an earlier vertex and both halves must exist as directed edges or nested shortcuts. Older snapshots (before version 3) and snapshots that fail these checks are rebuilt from the same pass over the graph. The checks cannot establish that costs are unchanged or that every necessary shortcut is present. Save the result of `snapshot()` again to reuse them on later loads.

If cancellation interrupts preparation or restoration, the resulting hierarchy returns `nil` for all queries, even in a later task. Its snapshot contains no levels or shortcuts. Restoring that snapshot with a fresh graph rebuilds the hierarchy.

**Characteristics:**
- **Preprocessing:** Depends on contraction order and the work of finding alternative routes before adding shortcuts.
- **Query Time:** Depends on the edges and shortcuts examined in both directions. Use `shortestDistance(from:to:)` to skip path reconstruction.
- **Space Complexity:** O(V + E + S) for S shortcuts
- **Requirements:** Nonnegative weights, hashable vertices, a vertex list and outgoing edges
- **Optimal:** Yes (exact shortest path)

**Use when:**
- Road-network-style graphs with many repeated queries
- Preprocessing cost can be amortised over many queries
- Need exact results significantly faster than Dijkstra
- Navigation, logistics, large-scale pathfinding

## Graph Traversal

BFS, DFS and orbit queries are core. Best-first and uniform-cost search use Pathfinding.

| Call | When the graph is explored |
| --- | --- |
| `let nearby = graph.searchStrategy(.bfs().withinHops(2))` | Saving a strategy reads no edges. |
| `graph.search(from: a, using: nearby)` | Each iterator explores as you request visits. |
| `graph.traverse(from: a, using: nearby)` | The call collects the visited vertices and edges before returning. |
| `graph.search(fromAnyOf: starts)` | Each iterator explores from all starting vertices in order of increasing hop count. |

For a single starting vertex, `traverse(from:)` and `search(from:)` default to DFS. Pass `using: .bfs()` for level order. With several starting vertices, the default is BFS so each visit records its nearest source. See <doc:ObservingAlgorithms> to share policies, order outgoing edges and limit hops, depth, cost or work.

Dijkstra, uniform-cost search and A* can also collect a traversal. Append `.traversal()` for every examined edge or `.traversal(edges: .relaxed)` for improvements alone. An improvement can be superseded later, so use `shortestPaths` for the final predecessor tree.

### Reachable vertices

`reachableVertices(fromAnyOf:)` expands each reachable vertex once across all sources. To apply a traversal policy, pass a ``TraversalAlgorithm``. A depth limit applies independently at each distinct source.
Built-in traversals share single-pass outgoing rows for the duration of this query.
An edge beyond one depot’s limit can still lead to a delivery from another depot.
Observers see each traversal’s own events, including examinations of shared edges.

```swift
let nearby = routes.reachableVertices(fromAnyOf: depots, using: .dfs().withinDepth(2, revisiting: .whenShallower))
```

### Walks with one successor per vertex

Use ``Orbit`` when a deterministic walk eventually revisits a vertex. It records the
initial path and one lap. Later steps can be looked up without repeating the traversal.

```swift
let next = [1, 2, 3, 1]
let route = Orbit(from: 0) { next[$0] }
// Visited vertices: [0, 1, 2, 3]. The cycle starts at step 1 and has period 3.
let destination = route[1_000_000_000]  // 1
```

The default strategy, `.firstVisit()`, hashes each vertex and evaluates its successor once.
Choose `.floyd()` for an `Equatable` vertex. It evaluates some successors several times and
uses constant working storage beyond the returned array. Both strategies support O(1) lookup by step.

A custom comparison can identify a state by the fields that determine its next step.
Here the machine transitions depend only on the current phase.

```swift
struct MachineState {
    var phase: Int
}
let cycle = Orbit(from: MachineState(phase: 0), using: .floyd(by: { $0.phase == $1.phase })) { state in
    MachineState(phase: (state.phase + 1) % 3)
}
```

For an equatable state, `.floyd().comparing(by: equivalent)` replaces the default comparison. Equivalent states must have equivalent successors.

All built-in strategies publish ``OrbitEvent`` values. Attach `.observing(.vertexDiscovered)`
to receive each recorded vertex in walk order. To supply another implementation, conform
to ``OrbitAlgorithm`` and return an orbit with `Orbit(vertices:cycleStart:)`.

### Depth-First Search (DFS)

**Best for:** Exploring deep into graph, detecting cycles

```swift
let result = graph.traverse(from: start, using: .dfs())

// Or with specific order
let preorder = graph.traverse(from: start, using: .dfs(order: .preorder))
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Order:** Preorder, postorder, or inorder (for binary graphs)

**Variants:**
- **Preorder:** Visit vertex before children
- **Postorder:** Visit vertex after children
- **Inorder:** Visit left child, vertex, right child (binary graphs)

Pass `.dfs(order: .postorder)` to process children first or `.dfs(order: .inorder)` on a binary graph. For a custom order, build a `DepthFirstOrder(makeObservation:)` and call its emission closure at the desired DFS events.

**Use when:**
- Topological sorting (postorder)
- Cycle detection
- Strongly connected components
- Memory-efficient traversal

### Breadth-First Search (BFS)

**Best for:** Level-by-level exploration, unweighted shortest paths

```swift
let result = graph.traverse(from: start, using: .bfs())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Order:** Level by level
- **Finds:** Shortest paths in unweighted graphs

**Use when:**
- Unweighted shortest paths
- Level-order traversal
- Finding connected components
- Social network distance analysis

### Best-First Search

**Best for:** Heuristic-guided exploration

```swift
let result = graph.traverse(
    from: start,
    using: .bestFirst(heuristic: .euclideanDistance(to: goal, of: \.coordinate))
)
```

**Characteristics:**
- **Time Complexity:** O((V + E) log V)
- **Space Complexity:** O(V)
- **Order:** By heuristic value, lowest first

**Use when:**
- Have heuristic information
- Want to explore promising paths first
- Custom exploration order needed

### Uniform Cost Search

**Best for:** Weighted graphs, early termination

```swift
let visits = graph.search(from: start, using: .uniformCostSearch(weight: .nonnegative(.property(\.weight))))
for step in visits {
    if step.currentVertex == goal { break }
}
```

**Characteristics:**
- **Time Complexity:** O((V + E) log V)
- **Space Complexity:** O(V)
- **Returns:** Lazy sequence
- **Allows:** Early termination

**Use when:**
- Want lazy evaluation
- May not need full exploration
- Weighted exploration with early exit

Uniform-cost search shares Dijkstra’s distance ordering. With `.dijkstra(weight: cost).skippingSettledDestinations()`, the search can skip cost lookups for edges to settled vertices. Keep the default when you need to inspect every tied arrival.

### Depth-Limited Search

Use `withinDepth(_:)` to bound each branch of the DFS tree. The initial revisit policy is `.never`. Repeated limits keep the smallest depth and the last explicit revisit policy. Add `revisiting: .whenShallower` to explore every vertex reachable within the limit, even if DFS takes a longer route first.

```swift
let branch = graph.traverse(from: start, using: .dfs().withinDepth(2))
let nearby = graph.traverse(from: start, using: .dfs().withinDepth(2, revisiting: .whenShallower))
```

With a depth limit of two, DFS can reach C through A → B → C and finish C before following A → C. Reopening C at depth one lets DFS follow C → D. The traversal lists C once and includes both tree edges into C.

Ordinary DFS takes O(V + E) time. With reopening and a limit of *d*, a vertex can be examined at most *d + 1* times because its depth must decrease on every revisit. If only the hop count matters, `.bfs().withinHops(2)` reaches each vertex at its minimum depth on the first visit.

### Iteratively Deepening DFS

**Best for:** Exploring successively deeper levels when the target depth is unknown

```swift
let result = graph.search(from: start, using: .iterativelyDeepeningDFS())
```

Use `.iterativelyDeepeningDFS(maxDepth: 5)` to stop after the pass at depth five. The first pass examines the source at depth zero. Each pass increases the depth limit by one until the search encounters no cutoff or reaches the supplied limit. Earlier levels can be examined repeatedly.

Iterative deepening and DFS with `.whenShallower` can revisit a vertex. For graphs whose outgoing edges may be read only once, each search iterator retains the edges it reads for those revisits. This can take O(E) extra space. Graphs with known repeatable rows, such as `InlineGraph`, read them again directly. Traversal policies and observers still run on each pass.

**Use when:**
- Don't know maximum depth
- Want depth-first traversal within each pass
- Want completeness of BFS

## Connected Components

Uses the **Connectivity** trait (enabled by default).

Group vertices by weak connectivity. Both DFS and union–find ignore edge direction. Use `reachableVertices(from:)` to follow outgoing edges or strongly connected components to require paths in both directions.

The default `connectedComponents()` uses DFS. Both weak and strong component results offer `componentIndex(for:)` and `areInSameComponent(_:_:)` for repeated lookups. Use `lazy.connectedComponents()` to consume one component at a time or `connectedComponents(storingIn:)` to write the labels into a vertex map.

### DFS-Based Connected Components

**Best for:** Most use cases

```swift
let components = graph.connectedComponents(using: .dfs())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Strategy:** Depth-first traversal
- **Default algorithm**

**Use when:**
- Standard component detection
- Simple and efficient
- Most common choice

### Union-Find Connected Components

**Best for:** Incremental graph construction

```swift
let components = graph.connectedComponents(using: .unionFind())
```

**Characteristics:**
- **Time Complexity:** O(E α(V)) where α is inverse Ackermann
- **Space Complexity:** O(V)
- **Strategy:** Disjoint set union
- **Near optimal:** α(V) is effectively constant

**Use when:**
- Building graph incrementally
- Dynamic connectivity queries
- Kruskal's MST (uses internally)

For an undirected network that grows one link at a time, keep a `DisjointSets` value. Add vertices with `insert(_:)`, join endpoints with `union(_:_:)`, and check connectivity with `areConnected(_:_:)`. This works with either Connectivity or Optimization. Rebuild the sets after deletions.

Use `componentSize(containing:)` to check how many stops a traveler can reach, including the starting stop. The query reads the size stored at the component root. An isolated stop returns 1 and an unknown stop returns `nil`.

Call `partition()` to save the current groups before adding another link. Groups and their members follow insertion order. Compare membership across snapshots because merging groups can change their indices.

```swift
var links = DisjointSets(["Depot", "Pier", "Market", "Park"])
links.union("Market", "Depot")
let morning = links.partition()
links.union("Pier", "Depot")
let reachable = links.componentSize(containing: "Pier")  // 3
let evening = links.partition()

let first = morning.group(containing: "Pier")  // ["Pier"]
let last = evening.group(containing: "Pier")   // ["Depot", "Pier", "Market"]
```

## Strongly Connected Components

Uses the **Connectivity** trait (enabled by default).

Find maximal strongly connected subgraphs in directed graphs.

The default `stronglyConnectedComponents()` uses Kosaraju, or Tarjan if the graph lists only outgoing edges. Kosaraju lists each component before the ones it leads to, Tarjan after them. To process components as Tarjan finishes them, iterate `lazy.stronglyConnectedComponents()` in reverse topological order.

### Tarjan's Algorithm

**Best for:** Single-pass SCC detection

```swift
let sccs = graph.stronglyConnectedComponents(using: .tarjan())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Passes:** Single DFS pass
- **Optimal:** Yes

**Use when:**
- Directed graphs
- Need efficiency
- Most common choice

### Kosaraju's Algorithm

Choose Kosaraju when you want to process each group before the groups it leads to.
For example, if an edge points from a prerequisite to a dependent module, the prerequisite's group comes first.

```swift
let sccs = graph.stronglyConnectedComponents(using: .kosaraju())
```

The first depth-first search follows outgoing edges. The second follows incoming edges in the order the graph supplies them.
If the graph lists only outgoing edges, the first search saves each edge under its destination in traversal order.
This takes O(V + E) time overall and up to O(V + E) extra space. The vertex list and each outgoing row are read once.
Use `.tarjan()` if you prefer the reverse component order and a single traversal.

### Condensation

Once you know the strongly connected components, reuse their indices and members. A quotient keeps one edge per ordered pair of groups and stores all original crossing edges on it. The quotient of another partition, such as a set of communities, can still contain cycles.

```swift
let components = imports.stronglyConnectedComponents(using: .tarjan())
let condensed = components.condensation(in: imports)
let communities = imports.communities()
let network = imports.quotient(by: communities.partition)
```

Compare `components.partition == communities.partition` to check whether the two results assign the same group indices. A `VertexPartition` can also serve as a dictionary key. Empty groups count, and changing the order of members inside a group preserves equality. Compare `groups` directly when member order matters.

A custom strategy that already has a `VertexPartition` can return it in constant time. For example, when rescoring the same communities, use `CommunityDetectionResult(partition: communities.partition, modularity: score)`. The result keeps the original group indices. `ConnectedComponentsResult(partition:)` and `StronglyConnectedComponentsResult(partition:)` also reuse the index. The strategy is responsible for establishing connectivity.

To keep a count instead of an array of edges, supply an initial value and update it once per crossing edge. Each ordered pair starts with its own value. Internal edges and edges with an unassigned endpoint are skipped. The result retains empty groups.

```swift
let counts = imports.quotient(by: communities.partition, initialEdgeValue: 0) { count, _ in
    count += 1
}
let totals = components.condensation(in: imports, initialEdgeValue: 0) { sum, edge in
    sum += traffic[edge]
}
```

**Best for:** Working with a graph that has cycles as if it had none

```swift
let clusters = imports.condensation()
for key in clusters.topologicalSort().sortedVertices {
    print(clusters[key] ?? [])  // The modules that import each other
}
```

Each component becomes one vertex of an acyclic ``KeyedGraph``, whose value lists the members. The value of an edge
lists every original edge between the two components. Pass `using:` to choose how the components are found.

- **Time Complexity:** O(V + E)

## Articulation Points & Bridges

Uses the **Connectivity** trait (enabled by default).

Find critical vertices (cut vertices) and edges (bridges) whose removal disconnects the graph.

### Tarjan's Algorithm

**Best for:** Finding all articulation points and bridges in a single pass

```swift
let result = graph.articulationPoints(using: .tarjan())  // Same as graph.articulationPoints()

// Check specific vertices and edges
if result.isArticulationPoint(vertex) {
    print("Removing this vertex disconnects the graph")
}
if result.isBridge(edge) {
    print("Removing this edge disconnects the graph")
}

// Access all results
print(result.cutVertices)  // Set of articulation points
print(result.bridges)      // Array of bridge edges
```

When writing a strategy, use `ArticulationPointsResult(in: graph, cutVertices: cuts, bridges: bridges)`. Supply one descriptor per bridge. On an undirected graph, callers can then test either orientation with `isBridge(_:)`.

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Strategy:** Single DFS pass with low-link values
- **Finds:** Both cut vertices and bridge edges
- **Optimal:** Linear time

**Use when:**
- Network reliability analysis (finding single points of failure)
- Identifying critical infrastructure in transportation networks
- Communication network vulnerability assessment
- Graph decomposition into biconnected components

## Minimum Spanning Tree

Uses the **Optimization** trait.

Both `minimumSpanningTree(weight:)` and `minimumSpanningForest(weight:)` use Kruskal. The tree query returns nil for empty or disconnected graphs. The forest query keeps all components. To process one accepted edge at a time, use `spanningTreeEdges(using:)`. The work before the first edge depends on the strategy.

- `.prim(weight:)` expands a root and yields each accepted edge before expanding its destination.
- `.kruskal(weight:)` sorts the edges on the first request.
- `.boruvka(weight:)` weighs the edges once. Each round scans those weights for the cheapest link out of each component, then yields one accepted edge per request.

The built-in strategies solve the undirected problem, so an edge joins its endpoints whichever way it points. To follow the links of the result in both directions, call `undirected()` before solving. The forest spans every component, including isolated vertices. Both results preserve the original descriptors and total weight.

Choose among equally cheap links with `.kruskal(weight: cost).breakingTies { id[$0] < id[$1] }`. Prim and Borůvka accept the same `breakingTies(by:)` modifier. Supply a strict weak ordering of edge descriptors. The comparison only applies to equal weights, so it can change which tree you see while preserving the minimum cost. Prim applies it to the current frontier, including after `startingAt(_:)`.

Kruskal and Borůvka use the graph’s edge list when it has one. On a lazy graph, supply all vertices, including isolated ones. The algorithms read each outgoing row once in vertex order.

```swift
let lines = LazyIncidenceGraph { (stop: Int) in stop == 0 ? [1, 2] : [] }
let network = lines.withVertices([0, 1, 2, 3])
let forest = network.minimumSpanningForest(using: .boruvka(weight: .unit))
// Two links connect stops 0, 1 and 2. Stop 3 stays isolated.
```

On a symmetric graph without an edge list, the earlier endpoint supplies the representative for each link. Give both incidences the same weight. Parallel links remain separate candidates. When a filter splits a pair, each surviving directed edge is a candidate.

### Kruskal's Algorithm

**Best for:** Sparse graphs

```swift
let mst = graph.minimumSpanningTree(using: .kruskal(weight: .property(\.weight)))
```

**Characteristics:**
- **Time Complexity:** O(V + E log(E + 1))
- **Space Complexity:** O(V + E)
- **Strategy:** Edge-based, greedy
- **Uses:** Union-Find internally
- **Optimal:** Yes

**Use when:**
- Sparse graphs (E close to V)
- Have all edges available
- Most common choice

### Prim's Algorithm

Choose Prim to grow a tree one link at a time. Read weights from an edge property with `.property`.

```swift
let mst = graph.minimumSpanningTree(using: .prim(weight: .property(\.weight)))
```

Prim can select links even when an edge carries a closure or another value without equality. Read the selected descriptors from `edges()` or `edge(from:to:)`. On a directed graph without edge equality, asking the result for the endpoints of a parallel edge only checks the ordered pair. On an undirected graph, `edgeIdentity(of:)` distinguishes parallel links.

Prim spans every component by default. Pass `.prim(weight: cost).startingAt(depot)` to `minimumSpanningTree(using:)` or `spanningTreeEdges(using:)` to select just the depot’s component. The resulting tree has no designated root.

If the stored edge value is the weight, use `.prim()`. If the graph stores a record, select the field to minimize. Here the depot and port belong to separate components.

```swift
import Graphs

struct Link {
    let metres: Int
}

let network = WeightedGraph<String, Link> {
    ("Depot", "Gate", Link(metres: 30))
    ("Gate", "Office", Link(metres: 10))
    ("Depot", "Office", Link(metres: 80))
    ("Port", "Pier", Link(metres: 20))
}

let forest = network.minimumSpanningForest(using: .prim(weight: .value(\.metres)))
let local = network.minimumSpanningTree(using: .prim(weight: .value(\.metres)).startingAt("Depot"))
precondition(forest.totalWeight == 60)
precondition(local?.totalWeight == 40)
```

Omit the start vertex for `minimumSpanningForest(using:)`. The 20 metres between the port and pier contribute to the forest and lie outside the depot’s component.

Prim considers both ends of each link. Directed graphs without stored incidence rows first index the edges, even when the start limits the result to one component. With constant-time endpoint and weight lookups, Prim takes O(V + E log(E + 1)) time and O(V + E) space.

### Borůvka's Algorithm

**Best for:** Parallel processing

```swift
let mst = graph.minimumSpanningTree(using: .boruvka(weight: .property(\.weight)))
```

**Characteristics:**
- **Time Complexity:** O((V + E) log(V + 1))
- **Space Complexity:** O(V + E)
- **Strategy:** Component-based
- **Parallelizable:** Yes
- **Optimal:** Yes

**Use when:**
- Can leverage parallelism
- Distributed computing
- Theoretical interest

## Maximum Flow

Uses the **Optimization** trait.

Call `graph.maximumFlow(from: source, to: sink, capacity: capacity)` for Edmonds–Karp. Use `using:` to choose a strategy. All three strategies accept the same capacity inputs.

A network can supply a vertex list and outgoing rows without a separate edge list. In that case the built-in maximum and minimum-cost strategies read each distinct listed vertex's row once, in vertex order. An undirected link supplies both directions and a loop counts once. When the network supplies an edge list, the strategies keep its ordering. Use a fresh input for each solve if the sequences are single-pass.

| What each edge carries | Example using Dinic |
| --- | --- |
| A number giving its capacity | `.dinic()` reads the whole stored value, just like `.dinic(capacity: .value)` |
| A record with a capacity field | `.dinic(capacity: .value(\.capacity))` |
| A label or no stored value, with one unit allowed per edge | `.dinic(capacity: .unit)` |
| A capacity kept in a separate property map | `.dinic(capacity: .map(capacities))` |

The shorthand `.dinic()` requires an `EdgeValuedGraph` whose payload conforms to `AdditiveArithmetic` and `Comparable`. Choose a type large enough for the total flow. The constant `.unit` uses `UInt`. To write unit flows into an `Int` map, pass `.uniform(1)`.

Read the cut and each pipe’s remaining capacity from the saved result without solving again. For a known pipe, use `flow.residualCapacity(of: pipe)`. The example below uses a network with a separate edge list so `saturatedEdges(in:)` can report every occurrence in order.

```swift
let flow = graph.maximumFlow(from: source, to: sink, capacity: capacity)
let cut = flow.minimumCut
let full = flow.saturatedEdges(in: graph)
let residual = flow.residualGraph(in: graph)
```

The built-in maximum-flow strategies share their ordered vertex and edge buffers with the result. This retains O(V + E) descriptors, including repeated pipe occurrences and isolated vertices. You can inspect the result more than once even if the input listings were single-pass. Keep endpoint lookups available to build the residual graph.

`minimumCut` separates this source from this sink. For the global minimum cut, use `graph.minimumCut(using:)`. A saturated edge has no remaining forward capacity and can lie outside the cut. In the residual graph, each arc identifies the original edge. A reverse arc records how much existing flow can be undone. Pass the original graph so its edge descriptors still identify the same pipes.

You can rebuild the residual graph in Core even when the network loads each outgoing row on demand. Here the saved cut includes an isolated pump at vertex 2. Sending three units back from 1 to 0 would undo all the flow in the pipe.

```swift
import Graphs

let pipes = LazyIncidenceGraph(neighbors: { (pump: Int) in pump == 0 ? [1] : [] })
let pipe = SimpleEdge(source: 0, destination: 1)
let saved = MaximumFlowResult(
    flowValue: 3, edgeFlows: [pipe: 3], residualCapacities: [pipe: 0],
    cutEdges: [pipe], sourceSideVertices: [0], sinkSideVertices: [1, 2]
)
let network = pipes.withVertices([0, 1, 2])
precondition(saved.saturatedEdges(in: network) == [pipe])
let residual = saved.residualGraph(in: pipes)
precondition(residual.vertexCount == 3)
precondition(residual.edges(from: 1, to: 0).map { residual[$0].capacity } == [3])
```

For a saved flow, `saturatedEdges(in:)` uses the edge list when available. With a vertex list and outgoing rows, it visits each distinct vertex once and preserves repeated pipes. Without either listing, it reports each saturated descriptor once in unspecified order. Built-in solvers retain the order of every occurrence, even if the input can be read only once.

When rebuilding the residual graph, the cut partitions supply the vertices if there is no vertex list. Without an edge list, the two saved maps supply the edge descriptors. The lazy graph reads the endpoints directly from each descriptor without loading any rows. If the graph provides a list, its order is preserved. Otherwise that order is unspecified. Checking whether the flow is maximum still needs the full network, including pipes the saved result might have missed.

Flow follows the direction of each edge. If your pipes work both ways, use `graph.undirected()`. Each edge then carries up to its capacity in either direction, and `flow(through:)` reports it on the descriptor that points along the flow.

Both ``MaximumFlowResult`` and ``MinimumCostFlowResult`` are read-only property maps. Use `graph.edges().grouped(by: flow)` to group the listed edges by load. For an undirected network, group `flow.edgeFlows.keys` to include both directions. Each lookup returns the total for that descriptor, so repeated occurrences share a value. A missing descriptor reads as zero. Check `flow.edgeFlows[edge]` when you need to distinguish it from an unused edge.

On a directed network with distinct edge descriptors, find a low-cost plan for three units. How much could ship from one hub using only the capacity reserved by that plan?

```swift
let reserved = graph.minimumCostFlow(from: source, to: sink, capacity: capacity, unitCost: price, demand: 3
)
let shipment = graph.maximumFlow(from: hub, to: sink, capacity: .map(reserved))
print(shipment.flowValue)
```

Use `flow.residualCapacity(of: edge)` to inspect one edge or `flow.isCutEdge(edge)` to test membership in the saved cut. Both lookups take expected O(1) time. Reading `flow.minimumCut` shares the same index, even when several crossing edges have equal descriptors.

On an undirected network, `roads.edges().filter(flow.isCutEdge)` finds each crossing road even if the map stores it in the opposite direction. Use `flow.cutEdges` to get the same crossings oriented from the source side to the sink side. Parallel roads still count separately. On a directed network a return edge is a separate connection and does not belong to that cut.

For Edmonds–Karp and Ford–Fulkerson, each `flowUpdated` event gives the new
flow through the original edge descriptor. If two occurrences share a descriptor
and each carries one unit, the updates report 1 and then 2. Undoing one unit
on a backward arc brings the total back to 1. Distinct parallel edges keep
separate totals. Dinic reports the size of each push.

### Ford-Fulkerson Method

The default breadth-first search takes a path with the fewest residual arcs, just as Edmonds–Karp does. For integral capacities you can choose depth-first search to follow one branch at a time. Both searches can undo earlier assignments through reverse arcs.

```swift
let maxFlow = graph.maximumFlow(from: source, to: sink,
    using: .fordFulkerson(capacity: .unit).augmentingPaths(using: .dfs())
)
```

Each search takes O(V + E) time and space. Breadth-first search makes O(V × E) augmentations in the worst case. With depth-first search, each augmentation adds at least one unit, so a maximum flow of F units takes at most F augmentations. Both searches need one final pass to rule out another path.

### Edmonds-Karp Algorithm

**Best for:** General flow problems

```swift
let maxFlow = graph.maximumFlow(from: source, to: sink,
    using: .edmondsKarp(capacity: .property(\.capacity))
)
```

**Characteristics:**
- **Time Complexity:** O(V × E²)
- **Space Complexity:** O(V + E)
- **Strategy:** BFS-based Ford-Fulkerson
- **Polynomial time:** Yes
- **Most common**

**Use when:**
- General-purpose flow problems
- Network routing
- Matching problems
- Default choice

### Dinic's Algorithm

**Best for:** Large flow networks

```swift
let maxFlow = graph.maximumFlow(from: source, to: sink,
    using: .dinic(capacity: .property(\.capacity))
)
```

**Characteristics:**
- **Time Complexity:** O(V² × E)
- **Space Complexity:** O(V + E)
- **Strategy:** Level graphs + blocking flows
- **Faster:** Than Edmonds-Karp in practice

**Use when:**
- Large networks
- Need better performance
- Bipartite matching

While building each level graph, Dinic emits `edgeExamined` for every residual
arc it checks, including arcs with zero capacity. `pathAugmentationStarted`
lists the original edge descriptors from source to sink. A backward step
keeps the original descriptor because it undoes flow on that edge.
`flowUpdated` reports the amount pushed, working back from the sink.
`edgeBlocked` follows an update that uses the last of that arc’s capacity.

## Minimum Cost Flow

Uses the **Optimization** trait.

Find the cheapest way to route flow through a network, given per-edge capacities and unit costs. In an undirected graph, flow can use an edge either way at the same cost.

### Successive Shortest Paths

**Best for:** General minimum cost flow problems

```swift
// Minimum cost maximum flow (push as much flow as possible at minimum cost)
let result = graph.minimumCostFlow(from: source, to: sink,
    capacity: .property(\.capacity),
    unitCost: .property(\.cost)
)
print(result.flowValue)   // total flow achieved
print(result.totalCost)   // minimum cost for that flow

// Minimum cost flow with a demanded amount
let result2 = graph.minimumCostFlow(from: source, to: sink,
    capacity: .property(\.capacity),
    unitCost: .property(\.cost),
    demand: 10.0           // push exactly this much flow
)
print(result2.isFeasible) // false if demand exceeds max flow capacity

// Track the amount delivered and its cost after each augmentation.
let flow = graph.minimumCostFlow(from: source, to: sink,
    using: .successiveShortestPaths(
        capacity: .property(\.capacity),
        unitCost: .property(\.cost)
    ).observing(.cases().iterationCompleted) { totals in
        print(totals.totalFlow, totals.totalCost)
    }
)
```

**Characteristics:**
- **Time Complexity:** O((V + E) log(E + 2)) per Dijkstra search. SPFA takes O(V × E) with exact sums and can spend O(V) more per improvement checking for rounding cycles.
- **Space Complexity:** O(V + E)
- **Strategy:** Finds minimum-cost augmenting paths via Dijkstra with vertex potentials. SPFA finds the first path for negative costs and every path when shifting costs could lose precision.
- **Handles:** Flow rerouting via backward edges in the residual graph
- **Demand mode:** Push exactly a specified amount, or `nil` for max flow

A later path can undo an earlier assignment. In `pathAugmentationStarted`,
a `nil` entry in the path marks a backward residual arc.
Each `flowUpdated` event gives the new total on the original edge, so that value can decrease.

**Use when:**
- Route goods through a supply network at minimum cost
- Assignment and transportation problems
- Need minimum cost maximum flow
- Both capacity and per-unit cost are relevant

## Minimum Cut

Uses the **Optimization** trait.

Find the minimum total edge weight whose removal disconnects the graph, without specifying source or sink vertices.

### Stoer-Wagner Algorithm

**Best for:** Global minimum cut on weighted graphs

```swift
let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

// Or use the convenience method (defaults to Stoer-Wagner)
let sameResult = graph.minimumCut(weight: .property(\.weight))

// Access results
if let cut = result {
    print("Cut weight: \(cut.cutWeight)")
    print("Partition A: \(cut.partitionA)")
    print("Partition B: \(cut.partitionB)")
    print("Cut edges: \(cut.cutEdges)")

    // O(1) edge check
    if cut.isCutEdge(someEdge) {
        print("This edge crosses the partition")
    }
}
```

A custom strategy can return `MinimumCutResult(in: graph, cutWeight: weight, partitionA: left, partitionB: right, cutEdges: crossing)`. On an undirected graph, keep one entry per crossing edge. Both orientations then pass `isCutEdge(_:)`.

**Characteristics:**
- **Time Complexity:** O(V³)
- **Space Complexity:** O(V²)
- **Strategy:** Maximum adjacency ordering with vertex contraction
- **Supports:** Any `AdditiveArithmetic & Comparable` weight, such as an integer, a floating-point number or a `Duration`
- **Optimal:** Yes (exact solution)

**Use when:**
- Finding the weakest link that disconnects a network
- Network reliability analysis (complement to articulation points)
- Partitioning graphs into balanced communities
- VLSI circuit design and image segmentation

> Note: Edges count in both directions, so a directed graph and its `.undirected()` view have the same minimum cuts. Store one edge per physical link. Parallel and reciprocal edges each contribute their own cost.

## Graph Coloring

Uses the **Analysis** trait.

Assign colors to vertices so adjacent vertices differ.

### Greedy Coloring

**Best for:** Fast, simple coloring

```swift
let coloring = graph.coloring(using: .greedy())
```

The shorthand factories assign `Int` colors starting at zero. For a finite palette, the strategy initializer can infer the color type from your map or the result.

```swift
let conflicts = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
var colors = IndexedPropertyMap(count: 3, repeating: NamedColor?.none)
let summary = conflicts.coloring(storingIn: &colors, using: DSatur())
let plan: GraphColoring<Int, NamedColor> = conflicts.coloring(using: GreedyColoring())
```

The same rule applies to `WelshPowell()` and `SequentialColoring(using: .sorted(by: <))`. If a vertex already has neighbors in every color of the palette, it stays uncolored and `isProper` is false.

Greedy coloring depends on which vertex goes first. Choose an ordering strategy or supply a comparison. The graph only needs to list vertices and outgoing edges. The first call gives the busiest vertices first choice of color. The second keeps the graph's vertex order for equal priorities.

```swift
let busiest = graph.coloring(using: .greedy().ordered(using: .largestDegreeFirst()))
let scheduled = graph.coloring(using: .greedy().ordered { priority[$0, default: 0] > priority[$1, default: 0] })
```

Use `.greedy().ordered(using: .smallestLastVertex())` to remove low-degree vertices first and color them in reverse removal order.

The `ordered(by:)` closure must define a strict weak ordering. Use `ordered(using:)` for a reusable vertex ordering, including `.reverseCuthillMcKee()` or your own `VertexOrderingAlgorithm`. The equivalent `.sequential(orderUsing:)` factory accepts the same strategy. Attach `.observing` after choosing the order to receive the sequential coloring events. See <doc:AlgorithmInterfaces> for a worked example.

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Quality:** Approximate
- **Chromatic bound:** ≤ Δ + 1 (where Δ is max degree)
- **Default algorithm**

**Use when:**
- Need quick solution
- Approximate is acceptable
- Register allocation
- Scheduling

### DSatur (Degree of Saturation)

**Best for:** Better coloring quality

```swift
let coloring = graph.coloring(using: .dsatur())
```

Use `.dsatur().breakingTies { priority[$0] > priority[$1] }` for application priorities. DSatur compares the number of distinct neighboring colors first and degree second. The closure only decides ties that remain after both comparisons. Supply a strict weak ordering.

**Characteristics:**
- **Time Complexity:** O(V² + E)
- **Space Complexity:** O(V)
- **Quality:** Better than greedy
- **Strategy:** Color vertex with most colored neighbors first

**Use when:**
- Need better quality
- Can afford extra time
- Timetabling problems
- Frequency assignment

### Welsh-Powell

**Best for:** Degree-based ordering

```swift
let coloring = graph.coloring(using: .welshPowell())
```

**Characteristics:**
- **Time Complexity:** O(V log V + E)
- **Space Complexity:** O(V)
- **Quality:** Good for many graphs
- **Strategy:** Color high-degree vertices first

**Use when:**
- Graph has varying degrees
- Want balance of speed/quality
- Practical applications

## Matching without partitions

Use the Optimization trait to form as many disjoint pairs as possible, even when three people can all pair with one another. Each directed edge allows a pair in either direction. A loop cannot pair a person with themselves. Parallel edges contribute a single choice. The result retains one original edge per pair.

@Snippet(path: "Graphs/Snippets/MatchFriends")

Each matching is an undirected ``Forest``. Every pair forms one tree, and
each unmatched vertex forms a singleton. Use `matching.treeCount` to count
both, or `matching.partner(of:)` to look up one partner. Each incidence in
`matching.edges()` has a `base` descriptor from the input graph. Walking
the pair in reverse preserves that descriptor, even for a directed input.
`matching.matchingEdges` lists the original descriptors directly.

Both results conform to ``AdjacencyGraph``. From either endpoint,
`matching.adjacentVertices(of:)` lists just the selected partner. An unmatched
vertex has no neighbors in the matching, even if it had eligible partners in
the original graph.

Two matchings can pair the same vertices through different parallel edges.
Use `matching.contains(edge: incidence)` to check either direction of a selected pair.
Pass a ``MatchingEdge`` from the matching, such as a step from `outgoingEdges(of:)`.
The lookup checks the pair's position and endpoints and compares the selected input edge when its descriptor is equatable.
For descriptors without equality, use incidences from that matching or a copy of it.

On general graphs `maximumMatching()` selects Edmonds’ blossom algorithm, also available as `.blossom()`. It contracts odd cycles during a search and expands the matching along an augmenting path. The worst-case running time is O(V³ + E) with expected constant-time hashing.

Use `maximumMatching(storingPartnersIn:)` to write both sides of each pair to a vertex map. It returns the number of pairs and clears the entries for unmatched vertices. Like `maximumMatching()`, it selects Hopcroft–Karp when the graph type conforms to ``BipartiteGraph`` and Edmonds’ blossom algorithm otherwise. Pass `using:` to choose a strategy explicitly.

On a type conforming to ``BipartiteGraph``, the default remains Hopcroft–Karp and the result includes left and right partitions. If you have two distinct groups or need to optimize costs, use the bipartite operations below.

Both matching results offer `partner(of:)`, `isMatched(_:)` and `isUnmatched(_:)` for a single vertex. Both membership checks return false for a vertex outside the graph. Use `matching.contains(vertex: person)` to include everyone on the roster, paired or unpaired. On either concrete result, vertex and edge membership take expected O(1) time. Use `matchedVertices` and `unmatchedVertices` when you need the full sets.

A ``MatchingResult`` is itself a ``BipartiteGraph``. An unfilled shift stays on its original side even when it has no incident edges in the matching. Use `partition(of:)` to check one vertex or `leftPartition()` and `rightPartition()` to list both sides. Calling `maximumMatching()` on the selected forest uses Hopcroft–Karp. Use `maximumMatching(using: .blossom())` for the general matching result.

## Bipartite Matching

If a graph already stores the eligible pairs, `jobs.bipartiteView(using: .dfs())` infers the two sides. To assign workers to the left even in disconnected components, declare the side of each vertex. A same-side edge or self-loop makes the view `nil`. The view preserves edge descriptors, so a cost map can still use the original keys.

```swift
let declared = jobs.bipartiteView { isWorker($0) ? .left : .right }
let plan = declared?.maximumMatching(using: .hopcroftKarp())
```

Uses the **Optimization** trait.

Find maximum matching in bipartite graphs.

### Hopcroft-Karp Algorithm

**Best for:** Maximum cardinality matching

```swift
let matching = bipartiteGraph.maximumMatching(using: .hopcroftKarp())
```

**Characteristics:**
- **Time Complexity:** O(E√V)
- **Space Complexity:** O(V)
- **Finds:** Maximum cardinality matching
- **Optimal:** Yes

**Use when:**
- Bipartite graphs
- Job assignment
- Resource allocation
- Fastest bipartite matching when every pair is equally good

### Hungarian Algorithm

**Best for:** Assigning people to jobs, drivers to rides, or any two sets where some pairs are better than others

Each offer stores the cost of assigning one person to one shift. Check the two sides once with `bipartiteView()`. The view reads the original costs directly with `.value`.

```swift
let offers = WeightedGraph<String, UInt8>(edges: [
    ("Ada", "early", 200), ("Ada", "late", 250),
    ("Ben", "early", 150), ("Ben", "late", 220),
])

if let shifts = offers.bipartiteView() {
    let plan = shifts.maximumMatching(using: .hungarian(minimizing: .value))
    if let shift = plan.partner(of: "Ada") { print(shift) }  // late
}
```

Giving Ada the late shift costs 250 + 150 = 400 in total. The other assignment costs 200 + 220 = 420. Both totals exceed `UInt8.max`. The algorithm compares fixed-width integer sums exactly and returns the selected pairs.

For preference scores, use `.hungarian(maximizing: .value)`. Both objectives choose the largest number of pairs first.

**Characteristics:**
- **Time Complexity:** O(V × E log V) at worst
- **Space Complexity:** O(V + E)
- **Finds:** A matching with as many pairs as possible, and the least total cost among those
- Costs can be signed or unsigned and must be finite.
- The two sets can have different sizes, and pairs without an edge are not allowed

**Use when:**
- Pairs have a cost, distance, or score
- Nobody should stay without a partner just because their edge is expensive


## Topological Sort

Uses the **Connectivity** trait (enabled by default).

Put each task before every task that depends on it. If a cycle prevents a complete ordering, inspect the cycle witness in the result.

The default `topologicalSort()` uses DFS. Pick Kahn to control which ready vertex comes next. A comparison such as `.kahn().prioritizing { deadline($0) < deadline($1) }` must define a strict weak ordering.

### Kahn's Algorithm

**Best for:** Level-by-level ordering

```swift
let sorted = graph.topologicalSort(using: .kahn())
```

When only one task can run at a time, choose the next task from all ready tasks after each completion. Newly released tasks can overtake waiting tasks. Equal priorities retain readiness order.

```swift
let tasks = InlineGraph(edges: [("A", "B"), ("D", "E")])
let schedule = tasks.topologicalSort(using: .kahn().prioritizing(by: <))
// A, B, D, E
```

A priority queue raises the running time to O(E + V log V). In this example B runs before D, even though A and D were both ready at the start. The saved schedule still groups A with D and B with E.

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V + E) during sorting, including the destinations used to release successors
- **Strategy:** Remove vertices with no incoming edges
- **Detects cycles:** Yes

**Use when:**
- Need BFS-like ordering
- Build systems (dependencies)
- Task scheduling
- Course prerequisites

### DFS-Based Topological Sort

**Best for:** Postorder-based sorting

```swift
let sorted = graph.topologicalSort(using: .dfs())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V + C) for C cross edges. Observers also buffer outgoing edges on the active path.
- **Strategy:** DFS postorder, reversed

**Use when:**
- You want to observe how DFS classifies edges
- You need the reverse finish order of a depth-first traversal

### Generations

**Best for:** Running independent work in parallel

```swift
// Edges point from a module to what it depends on, so reverse them to build dependencies first.
let batches = modules.reversed().topologicalGenerations()  // [["Log"], ["Core"], ["Net", "UI"], ["App"]]
```

Each vertex is in the earliest generation after all of its predecessors. The result is `nil` when the graph has a cycle.

For a stream of ready batches, use `lazy.topologicalGenerations()`. It can yield a partial schedule before encountering a cycle. Use `topologicalGenerations()` to validate all dependencies before starting work.

- **Time Complexity:** O(V + E)

### Transitive Reduction

**Best for:** Finding redundant dependencies and simplifying drawings

```swift
if let essential = modules.transitiveReduction() {
    let redundant = modules.edges().filter { essential.destination(of: $0) == nil }
}
```

The result is a view of the same graph that hides every edge implied by a longer route. It is `nil` when the graph has
a cycle, in which case you can reduce its `condensation()`.

- **Time Complexity:** O(V × (V + E)) in the worst case

Both operations accept `using: .kahn()` or `using: .dfs()`. If the graph supplies its vertices or outgoing edges
only once, call `transitiveReduction()` directly. Both built-in sorts preserve that input for the reduced view,
including isolated vertices and the original order of each row. This can take O(V + E) space.

If you also need a separate topological order, use a repeatable graph or call `snapshot()` first. DFS and both
Kahn variants keep O(V) scheduling information. Reading the batches takes O(V) time without reopening the vertex
list or outgoing edges. Reducing a saved order reads the graph again and returns `nil` if the order is invalid or
the graph can no longer supply the original inputs.

```swift
let order = modules.topologicalSort(using: .kahn())
let batches = order.generations(in: modules)
let essential = order.transitiveReduction(in: modules)
```

### Passes over an ordered graph

Reuse one order to answer many questions. See <doc:TopologicalPropagation>
for a worked example that isolates all longest routes and finds their
shared vertices.

| Question | Operation | Trait |
| --- | --- | --- |
| Propagate labels with a custom recurrence | `propagated(initial:along:combining:)` | Core |
| Send labels from caller-owned storage | `propagate(storingIn:along:combining:)` | Core |
| Count paths to all destinations | `pathCounts(from:as:)` | Connectivity |
| Find signed minimum and maximum costs | `checkedShortestDistances(from:weight:)`, `checkedLongestDistances(from:weight:)` | Connectivity |
| Write signed minimum costs into a map | `shortestDistances(from:storingIn:using:)` with `.dag(weight:)` | Connectivity |
| Keep all optimal routes, including ties | `longestPathSubgraph(from:to:weight:)` | Connectivity |

These operations require a ``TopologicallyOrderedGraph``. Expect O(V + E)
time per pass when each label operation takes constant time.

### Counting Paths

**Best for:** Measuring how many ways lead from one vertex to another

```swift
let routes = wiring.pathCount(from: "in", to: "out")
let many = wiring.pathCount(from: "in", to: "out", as: Double.self)
```

Routes are counted without being listed. The result is zero when the destination is unreachable and `nil` when a route
can go around a cycle or the count exceeds the requested fixed-width integer range.

- **Time Complexity:** O(V + E)

### Critical Path

**Best for:** Finding what determines the length of a schedule

```swift
let critical = tasks.longestPath(weight: .value(\.days))
let remaining = tasks.longestPath(from: "build", to: "ship", weight: .value(\.days))
```

The first form looks anywhere in an acyclic graph and returns `nil` when there is a cycle. The second only needs the routes
between its endpoints to be acyclic, so it also works on a lazy graph.

Reuse a saved topological order to choose which tied route is encountered first and avoid sorting twice. Pass the same unchanged graph to both queries. An empty or cyclic order yields `nil`. A single vertex with no edges can win when every edge has negative weight.

```swift
let order = tasks.topologicalSort(using: .kahn().prioritizing(by: <))
let batches = order.generations(in: tasks)
let critical = order.longestPath(in: tasks, weight: .value(\.days))
```

- **Time Complexity:** O(V + E)

## Cycle Detection

Cycle tests are core. The path returned by `findCycle()` uses Connectivity.

Detect cycles in graphs.

### DFS-Based Cycle Detection

**Best for:** Directed graphs

```swift
let hasCycle = graph.isCyclic(using: .dfs())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Detects:** Back edges
- **Works:** Directed and undirected

### Union-Find Cycle Detection

Union-find checks whether an edge joins two vertices that are already connected. On an undirected graph, that edge closes a cycle. On a directed graph, DFS then checks whether the arrows lead back to a vertex on the current path.

```swift
let next = [0: [1, 2], 1: [2], 2: [0]]
let routes = LazyIncidenceGraph { (stop: Int) in next[stop, default: []] }
let service = routes.withVertices(0...2)
let hasCycle = service.isCyclic(using: .unionFind()) // true, 0 → 1 → 2 → 0
```

The check uses the graph’s edge list when available. Otherwise, it reads outgoing rows in vertex order and shares them with DFS. Each undirected link counts once. Two parallel links can form a cycle.

With linear enumeration and constant-time endpoint lookup, the check takes O(V + E α(V)) expected time. An independent edge list needs O(V) extra space. Sharing single-pass rows can take O(V + E) space. Use `isCyclic()` for a direct DFS check.

### Finding a Cycle

When a cycle is a mistake in the data, show which edges close it. The path starts and ends at the same vertex.

```swift
if let cycle = modules.findCycle() {
    print(cycle.vertices.joined(separator: " → "))  // App → Feed → App
}
```

On an undirected view, going back along the same edge does not count as a cycle. A failed
`topologicalSort()` reports the vertices of one cycle in `cycleVertices`.

### Breaking Every Cycle

**Best for:** Untangling modules, sorting data that contains a few mistakes

One cycle often hides others. `edgesBreakingCycles()` finds a few edges whose removal leaves none.

@Snippet(path: "Graphs/Snippets/UntangleImports")

- **Weights:** By default the result has few edges. With `weight:` it has a low total weight, so frequently used imports stay.
- **Quality:** Every edge in the result is needed. Up to 12 vertices that all reach each other get the best result, larger groups a good one. The exact answer is impractical for large groups. In a test on small random graphs, the method for large groups cut 4% more edges than necessary.
- **Undirected graphs:** Keep the edges of a `minimumSpanningForest(weight:)` instead.

## Structural Properties

Core operations.

Test high-level structural characteristics of a graph. Each predicate has a sensible default and an algorithm-selectable form.

```swift
// Is there a cycle?
let cyclic = graph.isCyclic()

// Is this an undirected tree or a directed tree pointing away from one root?
let tree = graph.isTree()

// Are all vertices connected when edge direction is ignored?
let connected = graph.isConnected()

// Can this root reach every vertex following outgoing edges?
let reachesAll = graph.canReachAll(from: root, using: .bfs())

// Is the graph 2-colorable (no odd cycles)?
let bipartite = graph.isBipartite()
```

### Choose a traversal or combine two checks

| Question | Default | Other choices |
| --- | --- | --- |
| Is the graph connected? | `.dfs()` | `.bfs()` or `.traversing(using:startingVertex:)` |
| Is there a cycle? | `.dfs()` | `.unionFind()` |
| Can vertices be split into two independent sets? | `.dfs()` | `.bfs()` for `isBipartite(using:)` or `bipartition(using:)` |
| Is this a tree? | `.dfs()` | `.singlePass()`, `.bfs()` or `.composite(connectedAlgorithm:cyclicAlgorithm:)` |

`graph.isConnected()` ignores direction. `graph.canReachAll(from: root)` follows outgoing edges using BFS by default. For example, 0 → 1 ← 2 is weakly connected, but a traversal from 0 cannot reach 2. Supply `using: .dfs()` or your own traversal to change how the graph is explored.

With `canReachAll(from:using:)`, the traversal must visit every vertex, including the root. A budget of zero therefore gives `false` even for a graph with one vertex. For weak connectivity, `isConnected(using: .traversing(using: search))` checks the remaining links even when the initial traversal visits no vertices. To restrict which links count, apply `filterEdges` to the graph first.

For a tree, `.dfs()` and `.bfs()` start at the root and count the vertices they reach. In a graph with V vertices and V − 1 edges, reaching every vertex uses all the edges, so none can close a cycle. On a directed graph, each non-root vertex must have exactly one incoming edge. Use `.singlePass()` to observe individual DFS discoveries, edge examinations and back edges.

These three strategies can work with single-pass listings. With only a vertex list and outgoing rows, they keep the rows for traversal while checking the edge count. Include every vertex, even a depot without any routes.

```swift
let routes = [[], [2], [], [1, 0]]
let deliveries = LazyIncidenceGraph(neighbors: { routes[$0] }).withVertices(routes.indices)
print(deliveries.isTree()) // true, rooted at depot 3
```

Adding an isolated depot makes the check fail. An observer receives the exact logical edge count even on an oversized graph. Without an observer, the row scan can stop at the first extra edge.

To choose connectivity and cycle checks independently, supply both strategies to `.composite`. They receive the original graph and may need to enumerate it again.

```swift
let isTree = graph.isTree(
    using: .composite(connectedAlgorithm: .bfs(), cyclicAlgorithm: .unionFind())
)
```

The composite accepts the empty graph. For a nonempty graph it checks the edge count and root first, then connectivity. It runs the cycle test only if those checks pass.

**Characteristics:**
- **Time Complexity:** O(V + E) for each predicate
- **Space Complexity:** O(V)
- **Built on:** Traversal and coloring primitives

**Use when:**
- Validating input assumptions before running an algorithm
- Classifying graph structure
- Guarding algorithms that require a tree, DAG, or bipartite graph

> Note: Eulerian, Hamiltonian, and planarity predicates have their own dedicated sections (see *Eulerian Paths and Cycles*, *Hamiltonian Paths and Cycles*, and *Planarity*).

## Eulerian Paths and Cycles

The decision is core. Building a trail uses the **Tours** trait.

An Eulerian trail visits every stored edge exactly once. On a directed graph, degree balance determines the start of an open trail. On an undirected view, either endpoint of odd degree can be the start. All vertices incident to an edge must belong to one connected region. Isolated vertices can be skipped. A nonempty edgeless graph has a zero-edge trail at its first vertex, and an empty graph has no trail.

Use `graph.hasEulerianPath()` or `graph.hasEulerianCycle()` for a decision. Pass a connectivity strategy such as `.bfs()` or `.dfs()` to check the vertices incident to an edge. A custom connectivity strategy can require repeatable reads.

### Hierholzer's Algorithm

If you need a route, ask for it directly. Each query makes its own pass over the graph. The default `eulerianPath()` and `eulerianCycle()` calls use Hierholzer’s algorithm.

```swift
let streets = InlineGraph(edges: [("Depot", "Park"), ("Park", "Depot")]).indexingIncomingEdges()
if let circuit = streets.eulerianCycle(using: .hierholzer()) {
    print(circuit.vertices)
}
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V + E)
- **Strategy:** Build cycles and merge
- **Optimal:** Linear time

**Use when:**
- Route planning (Chinese Postman)
- Circuit design
- DNA sequencing
- Network traversal

## Hamiltonian Paths and Cycles

Uses the **Tours** trait.

A Hamiltonian path visits every vertex exactly once. A graph with a vertex list offers path and cycle searches. A bidirectional graph can run custom Dirac and Ore tests. A graph with both capabilities also offers the standard tests and existence checks.

```swift
let path = graph.hamiltonianPath(from: start, to: end)
let cycle = graph.hamiltonianCycle()
```

If you need the route, call `hamiltonianPath()` or `hamiltonianCycle()` directly to avoid searching twice.

### Backtracking Algorithm

**Best for:** Small graphs

```swift
if let path = graph.hamiltonianPath(using: .backtracking()) {
    print("Found Hamiltonian path")
}
```

Both `hamiltonianPath(using:)` and `hamiltonianCycle(using:)` accept `.backtracking()`. Candidate order determines which solution you encounter first. The search can still backtrack after a poor choice.

| Candidate order | Effect |
| --- | --- |
| `.backtracking().orderingCandidates(by: .degreeBased)` | Try successors with fewer outgoing edges first. |
| `.backtracking().orderingCandidates(by: .nearestNeighbor)` | Uses the same out-degree rule as `.degreeBased`. Edge weights play no role. |
| `.backtracking().orderingCandidates(by: .random)` | Shuffle the successors. |
| `.backtracking().orderingCandidates { rank($0) < rank($1) }` | Use a caller-supplied strict weak ordering. |
| `.backtracking().orderingCandidates { from, a, b in distance(from, a) < distance(from, b) }` | Compare successors relative to the current vertex. Keep the ordering consistent for each origin. |

The `.heuristic()` factory selects degree-based ordering. It also accepts `.heuristic(.random)` or `.heuristic(.nearestNeighbor)`.

**Characteristics:**
- **Time Complexity:** O(V!)
- **Space Complexity:** O(V)
- **Strategy:** Exhaustive search with pruning
- **Decision problem:** NP-complete

**Use when:**
- Small graphs (< 20 vertices)
- Need exact solution
- Any tour will do. The search ignores edge weights.

### Testing for a Hamiltonian path or cycle

On a simple undirected graph with at least three vertices, Dirac’s minimum-degree test and Ore’s degree-sum test give sufficient conditions for a Hamiltonian cycle. The methods `satisfiesDirac()` and `satisfiesOre()` each use `.standard()`. Pass a different test with `using:`. A failed test leaves the question open.

The `hasHamiltonianCycle()` and `hasHamiltonianPath()` queries try both tests before falling back to backtracking. To choose the search, pass it with `using:`. Add `diracAlgorithm:` and `oreAlgorithm:` to replace or observe a test.

```swift
let hasTour = graph.hasHamiltonianCycle(using: .backtracking().orderingCandidates(by: .degreeBased))
```

## Path Enumeration

Uses the **Pathfinding** trait (enabled by default).

Enumerate every simple path between two vertices, not just the shortest one.

### All Paths (DFS)

**Best for:** Listing all distinct routes between two vertices

```swift
// Lazily enumerate every simple path from source to destination
for path in graph.allPaths(from: source, to: destination) {
    print(path.vertices)
}

// Bound the search by path length (number of edges)
let shortRoutes = graph.allPaths(from: source, to: destination, maxLength: 5)

// Or supply an algorithm explicitly
let paths = graph.allPaths(from: source, to: destination, using: .dfs(maxLength: 5))
```

Reject a turn before the iterator enters a branch or yields its final edge. Each `PathExtension` gives you `from`, `to`, the proposed `edge`, the `previousEdge` and the proposed edge count in `depth`. The first step has no previous edge. Chained rules must all pass, and the route still visits each original vertex at most once.

```swift
let options = roads.allPaths(
    from: depot, to: school,
    using: .dfs(maxLength: 8).allowingTraversal { step in
        guard let previous = step.previousEdge else { return true }
        return turnAllowed(previous, step.edge)
    }
)
```

To trace the search, attach `observing` to the strategy or the returned sequence.
Each observer receives a `PathExtension` after the cycle and length checks and
before the traversal rules. This includes steps a rule later rejects. Strategy
observers run first. Reading just the first path leaves later branches unexplored.

```swift
let roads = InlineGraph(edges: [("A", "B"), ("B", "D"), ("A", "D")])
var steps: [String] = []
let routes = roads.allPaths(
    from: "A", to: "D",
    using: .dfs().observing { steps.append($0.to) }
)
var iterator = routes.makeIterator()
precondition(steps.isEmpty)
precondition(iterator.next()?.vertices == ["A", "B", "D"])
precondition(steps == ["B", "D"])
```

**Characteristics:**
- **Time Complexity:** O(V!) worst case (exponential — there can be exponentially many paths)
- **Space Complexity:** O(V) per path, lazy sequence
- **Returns:** A lazy sequence of simple (loop-free) paths
- **Bounded:** Optional `maxLength` prunes paths exceeding a given number of edges

**Use when:**
- Need every alternative route, not just the optimal one
- Enumerating possibilities in small graphs
- Reachability analysis with path constraints
- Combine with `maxLength` to keep the search tractable

## Graph Isomorphism

Uses the **Isomorphism** trait.

Determine if two graphs are structurally identical.

Use `isIsomorphic(to:)` for a decision or `findIsomorphism(to:)` for a mapping from the first graph’s vertices to the second’s. Both default to VF2 and accept the same `using:` choices.

For a lazy graph, supply each vertex once, including isolated vertices. The search reads each outgoing row at most once per input. It preserves parallel edges and loops.

```swift
let oldLines = [[1, 1], [1, 2], [], []]
let newLines = [[], [3, 3], [], [0, 3]]
let before = LazyIncidenceGraph(neighbors: { oldLines[$0] }).withVertices(oldLines.indices)
let after = LazyIncidenceGraph(neighbors: { newLines[$0] }).withVertices(newLines.indices)
let stationIDs = before.findIsomorphism(to: after)
// [0: 1, 1: 3, 2: 0, 3: 2]
```

#### Match labels as you search

A symmetric graph may have several valid mappings. Supply the compatibility rules during the search so it can backtrack when a mapping fails a label check.

```swift
let mapping = left.findIsomorphism(
    to: right,
    using: .vf2()
        .matchingVertices { kindA[$0] == kindB[$1] }
        .matchingEdges { relationA[$0] == relationB[$1] }
)
```

The first argument always comes from the receiver and the second from the other graph. All chained rules must pass. Between each pair of mapped endpoints, parallel edges must admit a one-to-one pairing that satisfies the edge rules. This includes self-loops. Without rules the comparison is purely structural.

Both Weisfeiler–Lehman strategies accept the same modifiers. `includingIncomingEdges()` preserves the rules. Refinement narrows the candidates before the exact search checks compatibility.

### VF2 Algorithm

**Best for:** Practical isomorphism testing

```swift
let isomorphic = graph1.isIsomorphic(to: graph2, using: .vf2())
```

**Characteristics:**
- **Time Complexity:** O(V! × V²) worst case, much better in practice
- **Space Complexity:** O(V)
- **Strategy:** State space search with pruning
- **Difficult graphs:** When many candidates fail, the search divides the vertices into classes by their neighbors. An observed search skips this step and can take much longer.
- **Most efficient:** For practical graphs

**Use when:**
- Chemical structure comparison
- Pattern matching
- Network analysis

### Weisfeiler-Lehman

**Best for:** Graphs whose vertices have varied neighborhoods

```swift
let areIsomorphic = graph1.isIsomorphic(to: graph2, using: .weisfeilerLehman(maxIterations: 3))
```

**Characteristics:**
- **Strategy:** Sorts vertices into classes by their neighbors, then searches for an exact mapping within the classes
- **Exact:** The refinement only narrows the search, so the answer is always correct
- **Worst case:** Exponential, when refinement leaves most vertices in one class
- `.weisfeilerLehman(maxIterations: 3).includingIncomingEdges()` uses both incoming and outgoing neighbors in each refinement round

The default limit is ten rounds. Use `.enhancedWeisfeilerLehman(maxIterations:)` to select both directions directly. Adding `includingIncomingEdges()` to a configured strategy preserves its iteration limit. The limit applies only to refinement. The exact mapping search can continue after that.

**Use when:**
- Graphs are often not isomorphic, which refinement alone can show
- Vertices differ in their degrees or neighborhoods

## Random Graph Generation

Uses the **Generation** trait.

Generate random graphs with specific properties.

Each model can use a caller-supplied random number generator. To extend an existing mutable graph with a model, call `appendRandomGraph(into:vertexCount:using:)` on the strategy and pass the generator by reference. For repeatable experiments, start with the same seeded generator state and append `.withGenerator(generator)` to the model. The convenience methods select the following defaults.

| Convenience call | Equivalent model |
| --- | --- |
| `randomGraph(vertexCount:)` | `.erdosRenyi(edgeProbability: 0.5)` |
| `randomScaleFreeGraph(vertexCount:)` | `.barabasiAlbert(edgesPerVertex: 2)` |
| `randomSmallWorldGraph(vertexCount:)` | `.wattsStrogatz(averageDegree: 4, rewiringProbability: 0.1)` |

A simulation can keep the outgoing edges of each vertex alongside the generated
graph. With ``RandomGraphConstructible``, the graph type determines both
descriptor types. Pass `AdjacencyMatrix.self` to use the same function with a matrix.

```swift
func sample<V: Hashable, E, G: RandomGraphConstructible<V, E> & IncidenceGraph & VertexListGraph>(
    _ type: G.Type
) -> (graph: G, outgoing: [V: [E]]) {
    let graph = type.randomGraph(vertexCount: 20, edgeProbability: 0.1)
    var outgoing: [V: [E]] = [:]
    for vertex in graph.vertices() {
        outgoing[vertex] = Array(graph.outgoingEdges(of: vertex))
    }
    return (graph, outgoing)
}

let roads = sample(AdjacencyList.self)
print(roads.outgoing.count)  // 20
```

When you already have a graph, you can append a sample to a mutable view.
For example, the following view supplies a toll for each new road. The
model adds four vertices and one road for each pair, in creation order.

```swift
func appendSample<G>(_ model: some RandomGraphAlgorithm<G>, to graph: inout G) {
    var generator = SystemRandomNumberGenerator()
    model.appendRandomGraph(into: &graph, vertexCount: 4, using: &generator)
}

enum Toll: EdgeProperty { static let defaultValue = 0 }
var roads = AdjacencyList().withEdgeProperty(for: Toll.self) { _, _ in 5 }
appendSample(.independentEdges { _, _ in 1 }, to: &roads)
print(roads.edgeCount)  // 6
```

All four model factories accept a ``MutableGraph`` with hashable vertices.
Only creating a fresh graph with `randomGraph(vertexCount:using:)` requires
``RandomGraphConstructible``.

### Erdős-Rényi Model

**Best for:** Random graphs

```swift
let graph = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .erdosRenyi(edgeProbability: 0.1)
)
```

For independent draws with different probabilities, use `independentEdges`. The closure receives newly created vertex descriptors. For each distinct pair, the earlier vertex in creation order is the source. There are no self-loops or reverse draws. Return a finite probability in `0...1`. A deterministic rule and the same seeded generator reproduce the draws.

```swift
let sample = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .independentEdges { a, b in
        cluster(a) == cluster(b) ? 0.6 : 0.02
    }
)
```

**Characteristics:**
- **Each edge:** Independent probability
- **Simple:** Easy to analyze
- **Properties:** Predictable average degree
- **Time:** O(V + E log V) for E attempted edge insertions, or O(V²) if you observe events or use `independentEdges`

**Use when:**
- Testing algorithms
- Theoretical analysis
- Baseline comparisons

### Barabási-Albert Model

**Best for:** Scale-free networks

```swift
let graph = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .barabasiAlbert(edgesPerVertex: 3)
)
```

Only vertices added in this call can become targets. Each accepted edge adds one
to the degree of each endpoint. If the graph refuses an edge, the generator
leaves both degrees unchanged and skips that target for the rest of the round.
When all remaining candidates have degree zero, it draws uniformly.

**Characteristics:**
- **Power-law:** Degree distribution
- **Preferential attachment:** Rich get richer
- **Realistic:** Models real networks

**Use when:**
- Social networks
- Web graphs
- Biological networks
- Realistic test data

### Watts-Strogatz Model

**Best for:** Small-world networks

```swift
let graph = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0.1)
)
```

**Characteristics:**
- **High clustering:** Like regular graphs
- **Short paths:** Like random graphs
- **Small world:** Combines both properties

**Use when:**
- Social networks
- Neural networks
- Realistic connectivity patterns

## Clique Detection

Uses the **Cliques** trait.

Find complete subgraphs.

### Bron-Kerbosch Algorithm

**Best for:** Finding maximal cliques

```swift
let cliques = graph.cliques(using: .bronKerbosch())
```

For a group of at least four that includes a particular member, start with that member and search only among its neighbors. The search skips branches too small to qualify.

```swift
let groups = graph.lazy.cliques(using: .bronKerbosch().containing(member).minimumSize(4))
let examples = Array(groups.prefix(3))
```

By default either edge direction connects two members. For a mutual-follow group, use `.bronKerbosch().requiringReciprocalEdges().minimumSize(4)`. Every pair must be linked in both directions. That same rule determines whether required members are compatible and whether the clique can grow. It applies to both the lazy and collected queries.

Chain `containing` for several required members. Missing or mutually nonadjacent members yield no results. Supply a nonnegative `minimumSize`. Repeating it keeps the larger lower bound. You can apply the two modifiers in either order. Use the same strategy with `cliques(using:)` to collect every qualifying maximal clique. A maximal clique cannot grow by adding a vertex, so it need not be the largest clique in the graph.

In Core, call `strategy.maximalCliques(in: graph)` to stream groups or `strategy.cliques(in: graph)` to collect them. Enable Cliques for Bron–Kerbosch and the `graph.lazy.cliques(using:)` and `graph.cliques(using:)` queries.

To write a strategy of your own, conform to ``MaximalCliqueSequenceAlgorithm`` and implement `maximalCliques(in:)`. The default `cliques(in:observation:)` collects the stream in order and forwards its events. Supply your own implementation if the search has a faster way to collect every clique.

Within `withTaskCancellation`, the default collector checks for repeated members before requesting the next clique. If a member comparison or hash cancels the task, collection stops and discards the partial result. On an ordinary graph, collection keeps the first occurrence of each member even when the task is cancelled.

For a saved result, `cliques(containing:)` selects groups that include a member. Use `result.contains(clique: [a, b])` to look for an exact match. If the result contains only the triangle `[a, b, c]`, the pair forms a clique in the graph but the lookup returns `false`. A size or membership filter can also exclude a maximal clique.

**Characteristics:**
- **Time Complexity:** O(3^(V/3))
- **Space Complexity:** O(V)
- **Finds:** All maximal cliques
- **With pivoting:** Practical for sparse graphs

**Use when:**
- Social network analysis
- Protein interaction networks
- Finding communities

## Community Detection

Uses the **Analysis** trait.

Identify densely connected groups.

### Louvain Method

**Best for:** Large networks

```swift
let communities = graph.communities()
```

Louvain reads the vertex list and the outgoing edges of each distinct vertex once. You can use it directly on a graph that generates those rows on demand. Vertices without links still belong to the partition.

Louvain first moves single vertices between neighboring groups. Once that stops helping, whole groups join, and this repeats until no two groups gain from it. Groups never split again, so a single vertex can end up in a group that it would now leave. An observer sees each vertex of a joining group in a `vertexMoved` event.

The default resolution is 1. Use `.louvain(resolution: 1.5)` or `.louvain().withResolution(1.5)` to adjust it. Higher values tend to favor smaller communities. Compare the returned partitions to see which groups split.

Choose which vertices get the first chance to move, even when the graph has no incoming rows. The ordering strategy runs once and each pass reuses its order. Visit order can change the partition. Returned members still follow vertex-list order.

```swift
let groups = network.communities(
    using: .louvain()
        .ordered(using: .largestDegreeFirst())
        .weighted(by: .edge { messages[$0] })
        .withResolution(1.5)
)
```

Louvain uses each link’s strength in the move scores and directed modularity. The default is one per link. Supply finite nonnegative `Double` strengths. Zero-strength links have no effect, and an all-zero network yields singleton communities with modularity zero.

Use `communityIndex(for:)` and `areInSameCommunity(_:_:)` on the result. To treat communities and connected components uniformly, use their `partition` values with `groupIndex(for:)` and `areInSameGroup(_:_:)`.

**Characteristics:**
- **Time Complexity:** O(V log V)
- **Space Complexity:** O(V + E)
- **Strategy:** Modularity optimization
- **Result:** A partition of the graph’s vertices

**Use when:**
- Social networks
- Large graphs
- Comparing partitions at different resolutions

## Centrality Measures

Uses the **Analysis** trait.

Read the algorithm’s scores from `values`. Use `mostCentralVertex()` for a single leader or `verticesByCentrality()` for the whole ranking in descending order. A single-leader query stops at the first vertex with the highest raw score. Tied vertices keep the order of the graph. Separately, `normalizedCentrality(for:)` scales the observed range to 0 through 1, returning zero for equal scores. This scale is available even when you request raw scores with `unnormalized()`.

Check `result.isComplete` before using a centrality ranking. A complete result has one score per vertex. An empty graph gives a complete, empty ranking. If a strategy cannot compute all scores, it returns `.incomplete` and discards partial rankings. The same applies if a custom strategy supplies a NaN score to `CentralityResult`. Positive and negative infinity remain valid scores. An iterative strategy can produce a complete ranking at its iteration limit. To check PageRank convergence, use `centrality(storingIn:using:)`.

### Degree Centrality

**Best for:** Simple importance measure based on connections

```swift
let centrality = graph.centrality(using: .degree())
```

The default `centrality()` uses degree centrality. It divides each out-degree by the largest out-degree when that maximum is positive. Use `.degree().unnormalized()` or `.degree(normalized: false)` for raw counts.

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Measures:** Number of outgoing edges
- **Simple:** Fastest centrality measure

**Use when:**
- Need quick importance ranking
- Local influence matters
- Social network analysis
- Default centrality measure

### PageRank

**Best for:** Web graphs and link-based importance

```swift
let centrality = graph.centrality(using: .pageRank(dampingFactor: 0.85))
```

To compare readership across audiences, keep the same damping factor and convergence tolerance and supply a different personalization map for each run. The personalized query throws if the weights are invalid.

```swift
let rank = PageRank<AdjacencyList>(dampingFactor: 0.9).converging(to: 1e-8)
let global = articles.centrality(using: rank)
let local = try articles.centrality(using: rank.personalized(by: readership))
```

Use `rank.weighted(by: .edge { clicks[$0] })` to distribute outgoing probability in proportion to clicks. Links with strengths 3 and 1 get three quarters and one quarter of their source’s outgoing mass. Each parallel link counts separately. A source with no positive outgoing strength redistributes its mass through the restart distribution. Supply finite nonnegative `Double` values. You can apply `weighted(by:)` before or after `personalized(by:)`.

The defaults are `dampingFactor: 0.85`, `maxIterations: 100` and `tolerance: 1e-6`. The damping factor controls how much probability follows links. The personalization map distributes restarts and the mass from vertices without outgoing links. On a nonempty graph, supply finite nonnegative weights with at least one positive entry. Invalid weights throw `PageRankError.invalidPersonalization`.

Use `.pageRank(personalization: readership)` to supply the map directly. With `.pageRank().personalized(by: readership).converging(to: 1e-8)`, you can set the tolerance before or after personalization. Both forms preserve the damping factor and iteration limit.

**Characteristics:**
- **Time Complexity:** O(k × (V + E)) where k is iterations until convergence
- **Space Complexity:** O(V)
- **Measures:** Importance based on incoming links
- **Handles:** Dangling nodes (vertices with no outgoing edges)

**Use when:**
- Web graph analysis
- Citation networks
- Influence propagation
- Link-based ranking

### Betweenness Centrality

**Best for:** Identifying bottlenecks and bridge vertices

```swift
let centrality = graph.centrality(using: .betweenness())
```

For travel times, give Brandes a strategy that saves every optimal predecessor. The default uses a specialized breadth-first pass. You can also supply `.bfs().recordingAllPredecessors()` to observe the individual searches. Dijkstra requires the Pathfinding trait.

```swift
let bridges = roads.centrality(
    using: .betweenness(using: .dijkstra(weight: time).recordingAllPredecessors())
        .unnormalized()
)
```

Each source needs a complete search. Use positive costs so that distance strictly increases along every predecessor edge. If a search is interrupted or an optimal predecessor has equal or greater distance, the whole query returns empty `values`. Parallel edges count as distinct routes. The algorithm sorts reachable vertices by distance, counts routes, then accumulates dependencies in reverse order without enumerating paths. Observers receive the inner search events. Use `.betweenness(using: search, normalized: false, isDirected: false)` for raw unordered pairs on a graph storing both directions.

Scores are normalized by default. Use `.betweenness().unnormalized()` or `.betweenness(normalized: false)` to count contributions from ordered pairs. When each undirected edge is stored in both directions, `.betweenness(isDirected: false).unnormalized()` counts each pair once. For example, on a three-vertex path the middle vertex scores 1 for the unordered pair of endpoints and 2 for the two ordered pairs.

**Characteristics:**
- **Time Complexity:** O(V × (V + E)) by default. A supplied search adds O(V log V + E) processing per source to its own search cost.
- **Space Complexity:** O(V + E) beyond the supplied search
- **Measures:** How often vertex appears on shortest paths
- **Algorithm:** Brandes' algorithm

**Use when:**
- Network resilience analysis
- Finding critical nodes
- Transportation networks
- Communication bottlenecks

### Closeness Centrality

**Best for:** Identifying vertices close to all others

```swift
let centrality = graph.centrality(using: .closeness())
```

**Characteristics:**
- **Time Complexity:** O(V × (V + E))
- **Space Complexity:** O(V)
- **Measures:** Average distance to all other vertices
- **Handles:** Disconnected components (returns 0 for unreachable vertices)

**Use when:**
- Information spreading
- Epidemic modeling
- Finding central hubs
- Average reachability analysis

### Centrality from travel costs

Use the Analysis trait to compare outgoing distances. Both `.closeness()` and `.harmonic()` count hops by default. For travel times, supply a complete distance strategy. The following example also uses the Pathfinding trait.

```swift
import Graphs

let roads = WeightedGraph<String, UInt> {
    ("Depot", "Pier", 4)
    ("Depot", "Park", 2)
}
let closeness = roads.centrality(using: .closeness(using: .dijkstra(weight: .value)))
let harmonic = roads.centrality(using: .harmonic(using: .bfs()))
let reach = roads.eccentricities(weight: .value)
let stops = ["Depot", "Pier", "Park", "Museum"]
let groups = stops.grouped(by: reach)
precondition(reach.radius == .finite(4) && reach.diameter == .infinite)
precondition(groups[.finite(4)] == ["Depot"])
precondition(groups[.infinite] == ["Pier", "Park"])
precondition(groups[nil] == ["Museum"])
```

The depot reaches both stops. Neither stop has a route back, so both have infinite eccentricity. The museum is absent from the graph and has no saved value. Grouping by `reach` reads the saved costs without running another search.

Closeness is the reciprocal of the mean distance to the other vertices. A missing destination or a zero total gives zero. Harmonic centrality sums reciprocals of positive distances. Unreachable and zero-cost destinations contribute zero. Use nonnegative finite distances for both measures.

Eccentricity is the greatest outgoing distance. It is infinite if any destination is unreachable. The radius is the smallest eccentricity and the diameter is the largest. Read both from one result to share the searches, or call `roads.diameter(weight: .value)` for one of them. Empty graphs have neither. With `weight:` alone, the searches use Dijkstra. Pass `using: .bfs()` to count hops, or another strategy for negative weights.

A work limit can leave reachable destinations unsettled. If that happens, `eccentricity(of:using:)` returns `nil`. A single incomplete search also leaves `eccentricities(using:)`, closeness and harmonic centrality without scores, and both radius and diameter are `nil`. Check `reach.isComplete` to distinguish an interrupted search from a complete result for an empty graph. A vertex that cannot reach every destination still contributes an infinite eccentricity to a complete result.

### Eigenvector Centrality

A link from one page to another contributes the source page’s score to the destination. A link from a highly ranked page therefore carries more influence.

```swift
let links = InlineGraph(edges: [("Index", "Help"), ("Help", "Index"), ("About", "Help")])
let scores = links.centrality(using: .eigenvector())
print(scores["Help"])
```

The graph must list vertices and outgoing edges. The first iteration uses incoming edges directly when available. Otherwise it collects incoming links from one scan of each distinct vertex’s outgoing edges. Even a single-pass graph can support many iterations.

Use `.eigenvector().weighted(by: .edge { endorsements[$0] })` to multiply each incoming neighbor’s contribution by the link strength. Values must be finite nonnegative `Double`s. A zero link contributes nothing. The weighted query caches incoming strengths in O(V + E) space and keeps them when you change the tolerance.

Set the iteration budget and tolerance with `.eigenvector(maxIterations: 200, tolerance: 1e-8)`. The defaults are 100 iterations and a tolerance of `1e-6`. Use `.converging(to:)` to adjust the tolerance while retaining the iteration budget.

For k iterations, the algorithm takes O(k × (V + E)) time with linear incidence enumeration and O(V + E) auxiliary space. With a nonpositive iteration limit it returns the initial scores without reading edges.

## Planarity

Uses the **Planarity** trait (enabled by default). Generator examples use GraphFamilies.

Test whether a graph can be drawn in the plane without edge crossings, and compute embeddings and drawings when it can.

### Planarity Testing

Can three utilities each reach three houses without crossings? Use the GraphFamilies trait to build K₃,₃. Run this example with `swift run --traits GraphFamilies,Planarity UtilityGraph`.

@Snippet(path: "Graphs/Snippets/UtilityGraph")

**Best for:** Deciding whether a graph is planar

A decision only needs the edges and their endpoints. If a network lists routes but cannot list every stop, you can still check whether the routes can be drawn without crossings.

```swift
func canDrawRoutes<G: IncidenceGraph & EdgeListGraph>(_ routes: G) -> Bool
where G.VertexDescriptor: Hashable {
    routes.isPlanar()
}
```

Without a vertex list, the test reads the edges at most once and ignores loops and repeated connections. An observer of Euler’s bound sees the number of distinct endpoints of non-loop edges. When a vertex list is available, the count includes isolated vertices. The separate `satisfiesPlanarEdgeBound()` query, embeddings and drawings all require that complete vertex set.

```swift
// Default planarity test (Left-Right algorithm)
let planar = graph.isPlanar()

// Choose a specific algorithm
let planar2 = graph.isPlanar(using: .leftRight())
let planar3 = graph.isPlanar(using: .eulerFormula())
let fitsDensityBound = graph.satisfiesPlanarEdgeBound()
// When storage guarantees one edge per unordered vertex pair and excludes loops,
// the density check can use the vertex and edge counts alone.
let fitsSimpleBound = simpleGraph.satisfiesPlanarEdgeBound(assumingSimpleGraph: true)
```

A vertex list and outgoing rows suffice for the density check. It counts each unordered pair of distinct endpoints once. An isolated station changes the bound even though it adds no routes.

```swift
let routes = [[1, 2, 3, 4], [2, 3, 4], [3, 4], [4], [], []]
let stations = LazyIncidenceGraph(neighbors: { (v: Int) in routes[v] })
let express = stations.withVertices(0 ..< 5)
let regional = stations.withVertices(0 ..< 6)
precondition(!express.satisfiesPlanarEdgeBound()) // Ten pairs exceed the limit of nine.
precondition(regional.satisfiesPlanarEdgeBound()) // The limit rises to twelve.
```

With single-pass input, choose the bound alone for a quick rejection or call `planarEmbedding()` directly for an exact answer.

**Characteristics:**
Both selectors use the Left–Right decision. Euler’s bound can reject dense graphs early. A graph
such as K₃,₃ passes the bound and still requires the full decision. Use `planarEmbedding()`
for a rotation system or obstruction, and a layout algorithm for drawing coordinates.

**Use when:**
- Circuit board / VLSI layout feasibility
- Graph drawing and visualization
- Detecting K5 / K3,3 minors

### Planar Embedding

A network can list all stations and generate the lines leaving each one on demand. Supply every station, including those with no service. The built-in embedding and drawing strategies use the edge list in its original order when available. Otherwise they read each distinct station’s outgoing row at most once in vertex order.

```swift
let lines = [[1, 3], [2], [3], [], []]
let ring = LazyIncidenceGraph(neighbors: { lines[$0] }).withVertices(lines.indices)
let result = ring.planarEmbedding()
if let layout = result.embedding?.straightLineDrawing() {
    print(layout.positions.count) // 5, including the isolated station
}
```

With only outgoing rows and a vertex list, use `result.isPlanar` for the decision. On a nonplanar graph the embedding search also builds a certificate. If you have an edge list and only need the decision, `isPlanar()` skips that work.

**Best for:** Computing a combinatorial embedding (rotation system) or a non-planarity certificate

```swift
let result = graph.planarEmbedding()              // default: Left-Right
let result2 = graph.planarEmbedding(using: .leftRight())

switch result {
case .planar(let embedding):
    // Clockwise neighbor order around each vertex
    let order = embedding.neighbors(of: vertex)
    let faces = embedding.faces()                  // boundary cycles, incl. outer face
case .nonPlanar(let kuratowski):
    // A K5 or K3,3 subdivision proving non-planarity
    print(kuratowski)
}
```

**Characteristics:**
The built-in strategy ignores loops and treats repeated or reversed edges as one undirected edge.
For V ≥ 3, the first 3V − 5 distinct undirected edges already prove nonplanarity.
The strategy can stop reading edges there and find a certificate in that prefix.

With constant-time endpoint access and expected constant-time hashing, building the simple graph
takes O(V + E). Sorting the incident edges for a planar rotation takes at most O(V log V).
Extracting a certificate can require O(V) additional planarity tests on graphs with O(V) edges each.

**Use when:**
- Need the actual planar structure, not just a yes/no
- Face traversal / dual graph construction
- Producing a certificate of non-planarity

### Planar Drawing

**Best for:** Assigning crossing-free straight-line coordinates

```swift
// Straight-line grid drawing (Chrobak-Payne algorithm)
if let drawing = graph.planarDrawing() {
    for vertex in graph.vertices() {
        let point = drawing.position(of: vertex)   // integer grid coordinate
        print(point)
    }
    print(drawing.width, drawing.height)           // bounding box
}

// Equivalent explicit form
let drawing2 = graph.planarDrawing(using: .chrobakPayne())
```

The `.straightLine()` factory selects the same Chrobak–Payne algorithm.

To observe or replace the embedding step, use `graph.planarDrawing(using: .chrobakPayne().embedding(using: .leftRight()))`. The embedding must cover the graph’s simple undirected projection. A custom strategy can return a rotation that belongs to another graph. In that case the drawing returns `nil` and observers receive only `.started`. The `.nonPlanarFound` event means the embedding strategy reported a nonplanar graph.

When you have already computed an embedding, draw its rotation system directly. This checks the neighbor lists and face walks for each component and returns `nil` for an invalid planar rotation. It skips another planarity search.

```swift
if let saved = graph.planarEmbedding().embedding {
    let drawing = saved.straightLineDrawing()
}
```

**Characteristics:**
- **Time Complexity:** O(V)
- **Space Complexity:** O(V)
- **Output:** Integer grid coordinates on an O(V) × O(V) grid, no edge crossings
- **Returns:** `nil` if the graph is not planar

**Use when:**
- Visualizing planar graphs
- Generating layouts for rendering
- Embedding graphs on a coordinate grid

## Vertex Ordering

Uses the **Analysis** trait.

Choose which vertices to visit first. For example, schedule the classes with the most conflicts first so they have more time slots to choose from.

If the graph lists only outgoing edges, the built-in degree and bandwidth orderings build incoming rows in vertex-list order. They scan each distinct vertex once and use O(V + E) extra space. The order of neighbors can break ties in Reverse Cuthill–McKee. A graph with incoming edges keeps its own row order. A comparison supplied to `.sorted(by:)` needs only the vertex list.

With a vertex list and hashable vertex descriptors, the same outgoing rows support ordering, coloring and community detection. Enable the **Analysis** trait for these built-in strategies.

```swift
let links = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
let order = links.vertexOrder()
let slots = links.coloring(using: .greedy().ordered(using: .largestDegreeFirst()))
let groups = links.communities(using: .louvain().withResolution(0.5).ordered(using: .sorted(by: <)))
```

On single-pass inputs, pass the strategy directly to `.greedy().ordered(using:)` to share those rows with coloring. A separate `vertexOrder()` query consumes its own input.

### Sort by an application priority

`graph.vertexOrder(using: .sorted { priority[$0] > priority[$1] })` sorts stably. Equivalent vertices keep their order in the graph. Use the same comparator in `.greedy().ordered(using: .sorted(by: precedes))` and `.louvain().ordered(using: .sorted(by: precedes))`. The ordering strategy emits each vertex in its final position.

### Largest degree first

`graph.vertexOrder(using: .largestDegreeFirst())` computes each degree once and sorts in descending order. Equal degrees retain vertex-list order. Pass the same strategy to `.greedy().ordered(using: .largestDegreeFirst())` to color high-degree vertices first. For priorities defined by your application, pass a comparison to `.greedy().ordered(by:)`.

### Smallest-Last Ordering

**Best for:** Improving greedy graph coloring

```swift
let ordering = graph.vertexOrder()                   // default: smallest-last
let ordering2 = graph.vertexOrder(using: .smallestLastVertex())

let position = ordering.position(of: vertex)           // index in the ordering
let first = ordering.vertex(at: 0)                     // vertex at a position
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Strategy:** Repeatedly remove the minimum-degree vertex; reverse the removal order
- **Optimizes:** Greedy coloring quality (bounds colors by graph degeneracy + 1)

**Use when:**
- Pre-ordering vertices before greedy coloring
- Computing graph degeneracy
- Register allocation

### Reverse Cuthill-McKee

**Best for:** Reducing matrix bandwidth

```swift
let ordering = graph.vertexOrder(using: .reverseCuthillMcKee())
```

**Characteristics:**
- **Time Complexity:** O(V + E log D), where D is the largest number of neighbors
- **Space Complexity:** O(V + E)
- **Strategy:** BFS from a low-degree vertex, then reverse the order
- **Edges:** Followed in both directions, so a directed graph and its undirected view get the same ordering
- **Optimizes:** Bandwidth/profile of the adjacency matrix

**Use when:**
- Sparse matrix reordering for numerical solvers
- Cache-friendly graph layouts
- Reducing fill-in for matrix factorization

## Cancelling an Algorithm

Cancellation is core. The betweenness example uses Analysis.

Use `withTaskCancellation` to let a synchronous algorithm stop when you cancel its task.
Pass the graph view that the closure receives to the algorithm.

```swift
let ranking = Task {
    try network.withTaskCancellation { network in
        network.centrality(using: .betweenness())
    }
}
ranking.cancel()
```

If the task is already cancelled, the closure never runs. During the closure, the view stops
supplying vertices and edges. An in-progress call to `next()` can finish. Searches, reachability
queries, unweighted distance queries and incidence snapshots also stop reading their roots.
If the task is cancelled when the closure returns or throws, `withTaskCancellation` throws
`CancellationError` even if the closure threw a different error.

Consume lazy sequences inside the closure. A custom algorithm that copies the graph and then
works only on the copy needs its own cancellation checks. Use `costFromBase` to adapt a cost
defined on the original graph.

### Check whether a search finished

A successful return from `withTaskCancellation` can still carry a partial answer.
Here the search reaches its expansion limit before it can settle vertex 1.

```swift
import Graphs

let roads = InlineGraph(edges: [(0, 1), (1, 2)])
var hops: [Int: Int] = [:]
let complete = try roads.withTaskCancellation { graph in
    graph.shortestDistances(fromAnyOf: [0],
        storingIn: &hops.propertyMap,
        using: .bfs().stoppingAfterExpanding(1)
    )
}
precondition(!complete)
precondition(hops == [0: 0])
```

The stored distance to vertex 0 is final. A missing entry for vertex 1 leaves its distance
unknown. Start a fresh query with an empty map.

### Decide when to publish writes

Cancellation can leave earlier writes in a caller-owned map. For example, a matching can
write one partner before the reverse assignment. Observer callbacks can also have lasting
effects. If callers need a complete result, build a fresh map inside the closure and publish
it only after the closure returns successfully and the algorithm reports completion.
See <doc:PropertiesAndPropertyMaps> for the behavior of individual operations.

## Algorithm Selection Guide

### By Problem Type

| Problem | Recommended Algorithm |
|---------|----------------------|
| Unweighted shortest path | BFS |
| Weighted shortest path | Dijkstra or A* |
| Repeated queries on large graph | Contraction Hierarchy |
| Best order for several stops, round trips | `shortestRoute(from:to:visiting:weight:)` |
| Negative weights | Bellman-Ford or SPFA |
| All pairs | Johnson (sparse), Floyd-Warshall (dense) |
| Minimum spanning tree | Kruskal (sparse), Prim (dense) |
| Maximum flow | Edmonds-Karp (general), Dinic (large) |
| Minimum cost flow | Successive Shortest Paths |
| Global minimum cut | Stoer-Wagner |
| Graph coloring | Greedy (fast), DSatur (quality) |
| Maximum matching with possible odd cycles | Edmonds’ blossom |
| Bipartite matching | Hopcroft-Karp |
| Assignment at the lowest cost | Hungarian |
| Topological sort | Kahn or DFS |
| Remove every directed cycle | `edgesBreakingCycles(weight:)` |
| Connected components | DFS (standard), Union-Find (incremental) |
| Articulation points | Tarjan |
| All simple paths | All Paths (DFS) |
| Planarity testing | Left-Right |
| Planar layout | Chrobak-Payne straight-line drawing |
| Vertex ordering | Largest degree first or smallest-last for coloring, reverse Cuthill–McKee for bandwidth |
| Tree properties | Rooted DFS or BFS, or separate connectivity and cycle checks |
| Strong components | Kosaraju or Tarjan |
| Visit every edge | Hierholzer |
| Visit every vertex once | Hamiltonian backtracking with optional candidate ordering |
| Graph isomorphism | VF2 or Weisfeiler–Lehman refinement with exact mapping |
| Maximal cliques | Bron–Kerbosch with optional size and membership constraints |
| Communities | Louvain with adjustable resolution |
| Vertex importance | Degree, PageRank, betweenness, closeness, harmonic or eigenvector centrality |

### By Graph Size

| Vertices | Consider |
|----------|----------|
| < 100 | Any algorithm works |
| 100-1000 | Avoid O(V³) algorithms |
| 1000-10000 | Use O(V + E) algorithms |
| 10000+ | Optimize carefully, consider approximations |

### By Graph Density

| Density | Sparse (E ≈ V) | Dense (E ≈ V²) |
|---------|----------------|----------------|
| MST | Kruskal | Prim |
| All-pairs | Johnson | Floyd-Warshall |
| Storage | AdjacencyList | AdjacencyMatrix |

## See Also

- <doc:AlgorithmInterfaces>
- <doc:ObservingAlgorithms>
- <doc:Architecture>
