# Algorithms Catalog

A comprehensive guide to all graph algorithms available in Swift Graphs.

## Overview

The headings below give the SwiftPM trait for each group of examples. Core operations are always available. Pathfinding and Connectivity are enabled by default on Swift 6.2 and later. The graph itself may also need a trait, such as GridGraph. See <doc:Architecture> to enable features and <doc:GraphConcepts> to check representation requirements.

The examples use the current checkout. Short excerpts share values from the surrounding text. Key paths such as `\.weight` refer to fields you define in your app. See <doc:PropertiesAndPropertyMaps> to read costs directly from a property key or add a named field.

## Shortest Path Algorithms

Unweighted queries are core. Enable Pathfinding for weighted strategies, including Dial and Dijkstra. Grid examples also use GridGraph.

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

Time-dependent Dijkstra works with absolute times. A leg reports its earliest arrival
when the traveler is ready at a given time. Include waiting for the next departure.
Leaving later must never yield an earlier arrival (FIFO). Return `nil` when no
service remains. A missed connection can change which route wins.

IDA* keeps only the current branch and its outgoing iterators. It repeats a
depth-first search with increasing limits on cost plus estimated remaining cost.
It trades repeated visits for a smaller frontier. Use an admissible nonnegative
estimate that is zero at each goal.

@Snippet(path: "Graphs/Snippets/WarehouseRoutes")

Jump Point Search runs A* over jumps and expands the result into original edges.
Use all four orthogonal directions or all eight directions. Every move costs one.
A diagonal may pass between blocked cells. Theta* instead tests line of sight
during relaxation. Its segments cannot touch blocked corners. The result is a
feasible polyline with no guarantee of globally minimum length.

Conflict-based search minimizes the sum of final arrival times within
`maximumSteps` per agent. A step moves along one edge or waits in place.
Agents stay at their goals and cannot share a vertex or swap across an edge
in one tick. Geometric crossings of distinct edges are allowed. A failed
bounded search leaves open the possibility of a longer solution.
The number of conflict branches can grow exponentially.

#### Choose among trade-offs

Widest and minimax optimize a single edge extreme. Both permit signed values.
For additive objectives, use `.multiObjectiveDijkstra(minimizing:_:)` with a
common numeric type, such as unsigned minutes and cents. Two vectors with the same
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

#### Repair a route or refine its guarantee

D* Lite keeps a reverse search toward a fixed goal. Use `moveStart(to:)` as the
agent advances. Lifelong Planning A* (`.lpaStar`) keeps the start fixed and
supports `moveGoal(to:)`. Both default to zero estimates. An optional heuristic
estimates from the moving start to the vertex for D* Lite, or from the vertex
to the current goal for LPA*. It must stay consistent after every edit and be
zero between identical vertices. Moving an endpoint with a heuristic recomputes
frontier priorities while retaining repaired distances. Changes apply only to
the planner and only in the specified edge direction. Batch overrides before asking
for the next distance or path. Rebuild the planner if the graph topology changes.
For floating-point distances, both planners use a zero heuristic. LPA* still
repairs forward. D* Lite repairs routes incrementally while all examined costs
and partial sums fit exactly. If rounding could change the ordering of routes,
the session switches to forward Dijkstra searches and caches the current route.
Moving the start or editing costs can then require a fresh search. Use scaled
integers for predictable incremental repair.
Use the planner from one execution context and keep observation callbacks read-only.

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


When each edge counts as one step, ask for the minimum number of steps between two vertices.

```swift
let steps = graph.unweightedDistance(from: start, to: goal)
```

The breadth-first search stops when it discovers the goal. It returns zero when the start and goal are the same vertex and `nil` when the goal is unreachable. Use `unweightedDistances(from:)` when you need distances to every reachable vertex. For configured searches, use `shortestDistance(from:to:using:)` and `shortestDistances(from:using:)` with `.bfs()`. An endpoint-only BFS stops at discovery. A query with an observer or a custom search strategy runs until the search yields the goal.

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

A school can be reached from two stations. Which station offers the fastest trip? Start BFS, Dijkstra, Dial or 0–1 BFS with `fromAnyOf:` to put every distinct station at distance zero. Each visit records one winning `origin`. When several stations tie, the first route that established the winning distance is kept. For a single destination, use `shortestPath(fromAnyOf:to:using:)` or `shortestDistance(fromAnyOf:to:using:)`. For many destinations, read `origin(of:)` on the settled paths to identify the starting station without reconstructing the route. Pass an initially empty map to `shortestDistances(fromAnyOf:storingIn:using:)` to choose where to store the costs.

See <doc:ReusingResults#Find-the-nearest-station> for a runnable example comparing the fastest routes with the fewest-hop route.

A BFS rule can inspect `candidate.context.origin`. For example, only trips from the second station may use a shuttle. Even when both stations reach the same junction, the trip from the second station can still take the shuttle. BFS keeps one discovery per station and vertex for snapshot rules. Each discovery and expansion counts towards the budget and can emit events. The search yields each vertex once. Use `settledPaths()` to follow the winning route through junctions reached by several stations. Endpoint rules and `withinHops` alone use a shared discovery table.

For every cheapest route from **one** station, apply `recordingAllPredecessors()` to Dijkstra. This preserves the configured traversal rules and cost limit. The search finishes the entire cheapest distance level because a zero-cost edge can add a route after the destination settles. An expansion budget that interrupts this level produces an empty result. Routes are vertex-simple, and parallel edges count separately.

When several destinations matter, pass the same strategy to `shortestPaths(from:using:)`. The ordinary result keeps one predecessor per reached vertex. With `recordingAllPredecessors()`, a ``ShortestPathsWithAllPredecessors`` result keeps an array of incoming edges per reached vertex except the source. It stores O(V + E) data and creates paths only when you request them.

```swift
let saved = roads.shortestPaths(from: "East", using: .dijkstra(weight: .value).recordingAllPredecessors())
let arrivals = saved.predecessors["Park", default: []]
let trip = saved.path(to: "School", in: roads)
let alternatives = saved.allPaths(to: "School", in: roads)
```

Keep the original graph unchanged. The first predecessor chain gives one path. To find all routes, the result follows every optimal incoming edge and skips vertices already on that branch. This matters when zero-cost edges form a cycle. Enumerating all paths can take exponential time.

An interrupted search has `isComplete == false` and empty maps. A completed search reports `.infinite` for listed vertices it could not reach under the chosen traversal rules and cost limit.

BFS, uniform-cost search, Dial and 0–1 BFS also support `recordingAllPredecessors()`. Tied routes can be numerous. To count the routes with the fewest hops, BFS adds counts from the previous level without building the paths.

```swift
let trips = routes.allShortestPaths(from: depot, to: school)
let count = routes.shortestPathCount(from: depot, to: school, using: .bfs())
```

BFS combines all routes that reach a vertex at the same depth. Use endpoint rules such as `allowing` or `excluding`, a `withinHops` limit, or `filterEdges` on the graph. The single-candidate form of `allowingTraversal` returns a ``ContextualBFSSearch``. It keeps one predecessor per vertex and origin, so `shortestPathCount` and `recordingAllPredecessors()` are unavailable.

Suppose a route must visit the station before reaching the school. Two paths might meet at the same junction, and only one has visited the station. Use `expanded(initialState:transition:)` to track whether the route has visited the station. Then ordinary BFS can keep both arrivals distinct and count every shortest route.

Choose a count type large enough for intermediate levels. A result of zero means the school is unreachable. A search budget that prevents finishing the preceding level produces `nil`.

### Small integer costs

For costs of zero or one, `.zeroOneBFS(weight:)` uses a deque. For larger bounded integers, `.dial(maximumEdgeWeight:weight:)` uses a circular array of buckets. Both accept `Int` costs and require all distances to fit in `Int`. Both support lazy visits, resumable paths, goal queries and complete trees. As with BFS and Dijkstra, use `settledPaths()` on uniform-cost search to share work between destinations.

@Snippet(path: "Graphs/Snippets/BoundedCosts")

### Signed route costs

Bellman–Ford and SPFA accept `shortestDistance(from:until:using:)`, `shortestPath(from:until:using:)` and `shortestDistances(from:using:)`. Each completes the single-source search before choosing the cheapest matching destination. A reachable negative cycle invalidates the result.

With the Connectivity trait, use `.dag(weight:)` for a signed route when the part of the graph between the endpoints is acyclic. The same strategy can minimize or maximize travel time in topological order.

```swift
let trips = WeightedGraph<Int, Int> {
    (0, 1, 3)
    (1, 2, -5)
    (0, 2, 1)
}
let cost = DAGPaths<WeightedGraph<Int, Int>, Int>(weight: .value)
let cheapest = trips.shortestPath(from: 0, to: 2, using: cost)  // 0 → 1 → 2
let dearest = trips.longestPath(from: 0, to: 2, using: cost)    // 0 → 2
let count = trips.pathCount(from: 0, to: 2)                     // 2
```

All three operations return `nil` for a cycle on a route between the endpoints. Cycles on branches that cannot reach the destination have no effect. If no route exists, the path queries return `nil` and the count is zero.

### Distances from one source

Use `shortestDistances(from:using:)` to compute costs to all reachable vertices. BFS counts edges. Dial accepts integer weights in a small range, and Dijkstra accepts any ``NonnegativeWeight``.

```swift
let stops = routes.shortestDistances(from: depot, using: .bfs())
let minutes = routes.shortestDistances(from: depot, using: .dial(maximumEdgeWeight: 15, weight: travelTime))
let sameMinutes = routes.shortestDistances(from: depot, using: .dijkstra(weight: .nonnegative(travelTime)))
```

Here, `travelTime` is a ``CostDefinition`` returning an `Int` in `0...15`. The dictionary includes the source at zero. Pass an initially nil vertex map with `storingIn: &distances` to read results from `distances` after the call. Custom distance strategies conform to ``ShortestDistancesAlgorithm``. For a custom search whose visits conform to ``BreadthFirstVisit``, use `graph.search(from: start, using: strategy).recordDepths(in: &distances)`.

On a graph with a vertex list, use `shortestPaths` when you also need the routes. BFS, Dijkstra and Dial save predecessor edges. A listed but unreachable vertex has infinite distance. A missing vertex has no entry.

```swift
let fewestRides = routes.shortestPaths(from: depot, using: .bfs())
let stations = fewestRides.path(to: school, in: routes)?.vertices
let saved = routes.shortestPaths(from: depot, using: .dijkstra(weight: .nonnegative(travelTime)))
let route = saved.path(to: school, in: routes)
```

A saved all-pairs table can supply a single-source tree. Read as many rows as needed while the original graph stays unchanged. A missing row returns `nil`.

```swift
let table = routes.shortestPathsForAllPairs(using: .bfs().allPairs())
let trips = table.shortestPaths(from: depot)
let stop = trips?.closestVertex(where: isStation)
let tree = trips?.bound(to: routes).tree()
```

The same `allPairs()` adapter works with Dijkstra, uniform-cost search, Dial, 0–1 BFS, Bellman–Ford and SPFA. It runs once per source. Reusing the table avoids repeating those searches.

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
- `.euclideanDistance(to:of:)` and `.manhattanDistance(to:of:)` read floating-point SIMD coordinates from vertex properties on platforms with the `simd` module.
- `.distance(to:using:)` - Any ``DistanceAlgorithm``
- `.init { vertex, graph in ... }` - Your own estimate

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
- **Space Complexity:** O(V)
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

### Floyd-Warshall Algorithm

**Best for:** All-pairs shortest paths, dense graphs

```swift
let allPaths = graph.shortestPathsForAllPairs(
    using: .floydWarshall(weight: .property(\.weight))
)
```

**Characteristics:**
- **Time Complexity:** O(V³)
- **Space Complexity:** O(V²)
- **Requirements:** None
- **Computes:** Shortest paths between all pairs
- **Optimal:** Yes

**Use when:**
- Need paths between all vertex pairs
- Graph is small (< 500 vertices)
- Dense graphs
- Can afford O(V³) time

### Johnson's Algorithm

**Best for:** All-pairs shortest paths in sparse graphs

```swift
let allPaths = graph.shortestPathsForAllPairs(
    using: .johnson(weight: .property(\.weight))
)
```

**Characteristics:**
- **Time Complexity:** O(V² log V + VE)
- **Space Complexity:** O(V²)
- **Requirements:** None
- **Uses:** Bellman-Ford + Dijkstra internally
- **Optimal:** Yes

**Use when:**
- Need all-pairs shortest paths
- Graph is sparse (E << V²)
- Faster than Floyd-Warshall for sparse graphs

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

### Contraction Hierarchy

**Best for:** Very fast repeated shortest-path queries on large static graphs

```swift
// One-time preprocessing — build the hierarchy
let ch = graph.contractionHierarchy(weight: .nonnegative(.property(\.weight)))

// Many fast queries reuse the same preprocessed hierarchy
let path1 = ch.shortestPath(from: a, to: b)
let path2 = ch.shortestPath(from: c, to: d)

// The strategy prepares the receiving graph on every call, so edits to edges and weights take effect
let path = graph.shortestPath(
    from: a,
    to: b,
    using: .contractionHierarchy(weight: .nonnegative(.property(\.weight)))
)

// Custom contraction order (optional — edge-difference heuristic used by default)
let ch2 = graph.contractionHierarchy(
    weight: .nonnegative(.property(\.weight)),
    vertexRank: { vertex in graph.outDegree(of: vertex) }  // Lower ranks are contracted first
)
```

**Characteristics:**
- **Preprocessing:** O(V log V + E) (amortised)
- **Query Time:** O(V log V) in the augmented graph (much faster in practice)
- **Space Complexity:** O(V + E) for shortcuts
- **Requirements:** Non-negative weights, bidirectional graph
- **Optimal:** Yes (exact shortest path)

**Use when:**
- Road-network-style graphs with many repeated queries
- Preprocessing cost can be amortised over many queries
- Need exact results significantly faster than Dijkstra
- Navigation, logistics, large-scale pathfinding

## Graph Traversal

BFS, DFS and orbit queries are core. Best-first and uniform-cost search use Pathfinding.

### Reachable vertices

`reachableVertices(fromAnyOf:)` expands each reachable vertex once across all sources. To apply a traversal policy, pass a ``TraversalAlgorithm``. A depth limit applies independently at each distinct source.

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

Use `traverse(from:)` to collect vertices and edges or `search(from:)` to consume visits lazily. Both default to DFS. Pass `using: .bfs()` for level order. See <doc:ObservingAlgorithms> to share policies, order outgoing edges and limit hops, depth, cost or work.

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
for step in graph.search(from: start, using: .dijkstra(weight: .nonnegative(.property(\.weight))).skippingSettledDestinations()) {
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

### Depth-Limited Search

Use `withinDepth(_:)` to bound each branch of the DFS tree. Add `revisiting: .whenShallower` to explore every vertex reachable within the limit, even if DFS takes a longer route first.

```swift
let branch = graph.traverse(from: start, using: .dfs().withinDepth(2))
let nearby = graph.traverse(from: start, using: .dfs().withinDepth(2, revisiting: .whenShallower))
```

With a depth limit of two, DFS can reach C through A → B → C and finish C before following A → C. Reopening C at depth one lets DFS follow C → D. The traversal lists C once and includes both tree edges into C.

Ordinary DFS takes O(V + E) time. With reopening and a limit of *d*, a vertex can be examined at most *d + 1* times because its depth must decrease on every revisit. If only the hop count matters, `.bfs().withinHops(2)` reaches each vertex at its minimum depth on the first visit.

### Iteratively Deepening DFS

**Best for:** Unknown depth, memory efficiency

```swift
let result = graph.search(from: start, using: .iterativelyDeepeningDFS())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(depth)
- **Combines:** BFS completeness + DFS memory efficiency
- **Memory optimal:** Yes for tree-like graphs

**Use when:**
- Don't know maximum depth
- Need memory efficiency of DFS
- Want completeness of BFS

## Connected Components

Uses the **Connectivity** trait (enabled by default).

Group vertices by weak connectivity. Both DFS and union–find ignore edge direction. Use `reachableVertices(from:)` to follow outgoing edges or strongly connected components to require paths in both directions.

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

## Strongly Connected Components

Uses the **Connectivity** trait (enabled by default).

Find maximal strongly connected subgraphs in directed graphs.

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

**Best for:** Conceptual simplicity

```swift
let sccs = graph.stronglyConnectedComponents(using: .kosaraju())
```

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
- **Passes:** Two DFS passes
- **Simpler:** Easier to understand

**Use when:**
- Learning/teaching
- Prefer simple implementation
- Performance difference negligible

### Condensation

Once you know the strongly connected components, reuse their indices and members. A quotient keeps one edge per ordered pair of groups and stores all original crossing edges on it. The quotient of another partition, such as a set of communities, can still contain cycles.

```swift
let components = imports.stronglyConnectedComponents(using: .tarjan())
let condensed = components.condensation(in: imports)
let communities = imports.detectCommunities()
let network = imports.quotient(by: communities.partition)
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
let result = graph.articulationPoints()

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

Find minimum-weight tree connecting all vertices.

### Kruskal's Algorithm

**Best for:** Sparse graphs

```swift
let mst = graph.minimumSpanningTree(using: .kruskal(weight: .property(\.weight)))
```

**Characteristics:**
- **Time Complexity:** O(E log E)
- **Space Complexity:** O(V)
- **Strategy:** Edge-based, greedy
- **Uses:** Union-Find internally
- **Optimal:** Yes

**Use when:**
- Sparse graphs (E close to V)
- Have all edges available
- Most common choice

### Prim's Algorithm

**Best for:** Dense graphs

```swift
let mst = graph.minimumSpanningTree(using: .prim(weight: .property(\.weight)))
```

Prim spans every component by default. To grow just the tree containing a particular vertex, use `.prim(weight: cost).startingAt(root)`.

**Characteristics:**
- **Time Complexity:** O((V + E) log V) with binary heap
- **Space Complexity:** O(V)
- **Strategy:** Vertex-based, greedy
- **Optimal:** Yes

**Use when:**
- Dense graphs (E close to V²)
- Need single tree growing process
- Good for online algorithms

### Borůvka's Algorithm

**Best for:** Parallel processing

```swift
let mst = graph.minimumSpanningTree(using: .boruvka(weight: .property(\.weight)))
```

**Characteristics:**
- **Time Complexity:** O(E log V)
- **Space Complexity:** O(V)
- **Strategy:** Component-based
- **Parallelizable:** Yes
- **Optimal:** Yes

**Use when:**
- Can leverage parallelism
- Distributed computing
- Theoretical interest

## Maximum Flow

Uses the **Optimization** trait.

Start with `maximumFlow(from:to:capacity:)` for Edmonds–Karp. Use `using:` for another strategy. When the flow is already computed, inspect the saved result without solving the network again.

```swift
let flow = graph.maximumFlow(from: source, to: sink, capacity: capacity)
let cut = flow.minimumCut
let full = flow.saturatedEdges(in: graph)
let residual = flow.residualGraph(in: graph)
```

`minimumCut` separates this source from this sink. For the global minimum cut, use `graph.minimumCut(using:)`. A saturated edge has no remaining forward capacity and can lie outside the cut. In the residual graph, each arc identifies the original edge. A reverse arc records how much existing flow can be undone. Pass the original graph so its edge descriptors still identify the same pipes.

### Ford-Fulkerson Method

**Best for:** Simple flow networks

```swift
let maxFlow = graph.maximumFlow(
    from: source,
    to: sink,
    using: .fordFulkerson(capacity: .property(\.capacity))
)
```

The default search follows the fewest residual arcs. Choose `.fordFulkerson(capacity: capacity).augmentingPaths(using: .dfs())` to follow one branch at a time. DFS requires integral capacities so each augmentation increases the flow by at least one. Both policies can undo earlier assignments along reverse arcs.

**Characteristics:**
- **Time Complexity:** O(E × maxFlow)
- **Space Complexity:** O(V + E)
- **Strategy:** Augmenting paths
- **Not polynomial:** Time depends on flow value

**Use when:**
- Small flow values
- Simple networks
- Educational purposes

### Edmonds-Karp Algorithm

**Best for:** General flow problems

```swift
let maxFlow = graph.maximumFlow(
    from: source,
    to: sink,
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
let maxFlow = graph.maximumFlow(
    from: source,
    to: sink,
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

## Minimum Cost Flow

Uses the **Optimization** trait.

Find the cheapest way to route flow through a network, given per-edge capacities and unit costs.

### Successive Shortest Paths

**Best for:** General minimum cost flow problems

```swift
// Minimum cost maximum flow (push as much flow as possible at minimum cost)
let result = graph.minimumCostFlow(
    from: source,
    to: sink,
    capacity: .property(\.capacity),
    unitCost: .property(\.cost)
)
print(result.flowValue)   // total flow achieved
print(result.totalCost)   // minimum cost for that flow

// Minimum cost flow with a demanded amount
let result2 = graph.minimumCostFlow(
    from: source,
    to: sink,
    capacity: .property(\.capacity),
    unitCost: .property(\.cost),
    demand: 10.0           // push exactly this much flow
)
print(result2.isFeasible) // false if demand exceeds max flow capacity

// Using the algorithm explicitly
let flow = graph.minimumCostFlow(
    from: source,
    to: sink,
    demand: nil,
    using: .successiveShortestPaths(
        capacity: .property(\.capacity),
        unitCost: .property(\.cost)
    )
)
```

**Characteristics:**
- **Time Complexity:** O(V × E × log V) per augmentation
- **Space Complexity:** O(V + E)
- **Strategy:** Finds minimum-cost augmenting paths via SPFA
- **Handles:** Flow rerouting via backward edges in the residual graph
- **Demand mode:** Push exactly a specified amount, or `nil` for max flow

**Use when:**
- Route goods through a supply network at minimum cost
- Assignment and transportation problems
- Need minimum cost maximum flow
- Both capacity and per-unit cost are relevant

## Minimum Cut

Uses the **Optimization** trait.

Find the minimum total edge weight whose removal disconnects the graph, without specifying source or sink vertices.

### Stoer-Wagner Algorithm

**Best for:** Global minimum cut on undirected weighted graphs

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

**Characteristics:**
- **Time Complexity:** O(V³)
- **Space Complexity:** O(V²)
- **Strategy:** Maximum adjacency ordering with vertex contraction
- **Supports:** Any `Numeric & Comparable` weight (integers and floating-point)
- **Optimal:** Yes (exact solution)

**Use when:**
- Finding the weakest link that disconnects a network
- Network reliability analysis (complement to articulation points)
- Partitioning graphs into balanced communities
- VLSI circuit design and image segmentation

> Note: Stoer-Wagner operates on undirected graphs. For directed graphs, apply the `.undirected()` view first. Store one edge per physical link. The view preserves parallel and reciprocal edges, each of which contributes its own cost.

## Graph Coloring

Uses the **Analysis** trait.

Assign colors to vertices so adjacent vertices differ.

### Greedy Coloring

**Best for:** Fast, simple coloring

```swift
let coloring = graph.colorGraph(using: .greedy())
```

Greedy coloring depends on which vertex goes first. On a bidirectional graph, choose an ordering strategy or supply a comparison. The first call gives the busiest vertices first choice of color. The second keeps the graph's vertex order for equal priorities.

```swift
let busiest = graph.colorGraph(using: .greedy().ordered(using: .largestDegreeFirst()))
let scheduled = graph.colorGraph(using: .greedy().ordered { priority[$0] > priority[$1] })
```

Use `.greedy().ordered(using: .smallestLastVertex())` to remove low-degree vertices first and color them in reverse removal order.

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
let coloring = graph.colorGraph(using: .dsatur())
```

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
let coloring = graph.colorGraph(using: .welshPowell())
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

On general graphs `maximumMatching()` selects Edmonds' blossom algorithm. It contracts odd cycles during a search and expands the matching along an augmenting path. The worst-case running time is O(V³ + E) with expected constant-time hashing. Use `maximumMatching(storingPartnersIn:using:)` to write the partners to a vertex map.

On a type conforming to ``BipartiteGraph``, the default remains Hopcroft–Karp and the result includes left and right partitions. If you have two distinct groups or need to optimize costs, use the bipartite operations below.

## Bipartite Matching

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

```swift
var shifts = KeyedGraph<String, Void, Int>()
for name in ["Ada", "Ben", "early", "late"] { shifts[name] = () }
shifts.addEdge(from: "Ada", to: "early", value: 1)
shifts.addEdge(from: "Ada", to: "late", value: 2)
shifts.addEdge(from: "Ben", to: "early", value: 1)
shifts.addEdge(from: "Ben", to: "late", value: 8)

if let shifts = shifts.bipartiteView() {
    let cost = shifts.costFromBase(.value { $0 })
    let plan = shifts.maximumMatching(using: .hungarian(minimizing: cost))
    plan.partner(of: "Ada")  // "late", because Ben would cost much more there
}
```

You can also write `.hungarian().minimizing(cost)` or `.hungarian().maximizing(value)`. Both choose the largest number of pairs first.

**Characteristics:**
- **Time Complexity:** O(V × E log V) at worst
- **Space Complexity:** O(V + E)
- **Finds:** A matching with as many pairs as possible, and the least total cost among those
- Costs can be signed or unsigned. Use `.hungarian(maximizing:)` for scores. Choose a numeric type whose magnitude can hold all intermediate sums and differences, including vertex potentials.
- The two sets can have different sizes, and pairs without an edge are not allowed

**Use when:**
- Pairs have a cost, distance, or score
- Nobody should stay without a partner just because their edge is expensive


## Topological Sort

Uses the **Connectivity** trait (enabled by default).

Order vertices in directed acyclic graph.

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

A priority queue raises the running time to O(E + V log V). A prioritized order can interleave generations, so reading its earliest generations scans the edges again.

**Characteristics:**
- **Time Complexity:** O(V + E)
- **Space Complexity:** O(V)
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
- **Space Complexity:** O(V)
- **Strategy:** DFS postorder, reversed
- **Simpler implementation**

**Use when:**
- Prefer DFS approach
- Already using DFS elsewhere
- Memory efficient

### Generations

**Best for:** Running independent work in parallel

```swift
// Edges point from a module to what it depends on, so reverse them to build dependencies first.
let batches = modules.reversed().topologicalGenerations()  // [["Log"], ["Core"], ["Net", "UI"], ["App"]]
```

Each vertex is in the earliest generation after all of its predecessors. The result is `nil` when the graph has a cycle.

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

Both operations accept `using: .kahn()` or `using: .dfs()`. When you need the order as well, keep it and reuse it with the original graph. FIFO Kahn records the ready batches during sorting, so reading generations needs no additional edge scan.

```swift
let order = modules.topologicalSort(using: .kahn())
let batches = order.generations(in: modules)
let essential = order.transitiveReduction(in: modules)
```

### Counting Paths

**Best for:** Measuring how many ways lead from one vertex to another

```swift
let routes = wiring.pathCount(from: "in", to: "out")
let many = wiring.pathCount(from: "in", to: "out", as: Double.self)
```

Routes are counted without being listed. The result is zero when the destination is unreachable and `nil` when a route
can go around a cycle.

- **Time Complexity:** O(V + E)

### Critical Path

**Best for:** Finding what determines the length of a schedule

```swift
let critical = tasks.longestPath(weight: .value(\.days))
let remaining = tasks.longestPath(from: "build", to: "ship", weight: .value(\.days))
```

The first form looks anywhere in an acyclic graph and returns `nil` when there is a cycle. The second only needs the routes
between its endpoints to be acyclic, so it also works on a lazy graph.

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

**Best for:** Undirected graphs

```swift
let hasCycle = graph.isCyclic(using: .unionFind())
```

**Characteristics:**
- **Time Complexity:** O(E α(V))
- **Space Complexity:** O(V)
- **Efficient:** For undirected graphs
- **Online:** Can detect during edge addition

### Finding a Cycle

When a cycle is a mistake in the data, show which edges close it. The path starts and ends at the same vertex.

```swift
if let cycle = modules.findCycle() {
    print(cycle.vertices.joined(separator: " → "))  // App → Feed → App
}
```

On an undirected view, going back along the same edge does not count as a cycle. A failed
`topologicalSort()` reports the vertices of one cycle in `cycleVertices`.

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
let reachesAll = graph.isConnected(using: .bfs().startingAt(root))

// Is the graph 2-colorable (no odd cycles)?
let bipartite = graph.isBipartite()
```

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

Uses the **Advanced** trait.

An Eulerian trail visits every stored edge exactly once. On a directed graph, degree balance determines the start of an open trail. On an undirected view, either endpoint of odd degree can be the start. All vertices incident to an edge must belong to one connected region. Isolated vertices can be skipped. A nonempty edgeless graph has a zero-edge trail at its first vertex, and an empty graph has no trail.

### Hierholzer's Algorithm

**Best for:** Finding Eulerian paths/cycles

```swift
// Eulerian cycle
if let cycle = graph.eulerianCycle(using: .hierholzer()) {
    print("Found Eulerian cycle")
}

// Eulerian path
if let path = graph.eulerianPath(using: .hierholzer()) {
    print("Found Eulerian path")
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

Uses the **Advanced** trait.

Visit every vertex exactly once.

### Backtracking Algorithm

**Best for:** Small graphs

```swift
if let path = graph.hamiltonianPath(using: .backtracking()) {
    print("Found Hamiltonian path")
}
```

Use `.backtracking().orderingCandidates(by: .degreeBased)` to try successors with fewer outgoing edges first. To choose a custom order, pass a comparison such as `.backtracking().orderingCandidates(by: <)` for comparable vertices. Both paths and cycles support these choices.

**Characteristics:**
- **Time Complexity:** O(V!)
- **Space Complexity:** O(V)
- **Strategy:** Exhaustive search with pruning
- **NP-Complete problem**

**Use when:**
- Small graphs (< 20 vertices)
- Need exact solution
- Any tour will do. The search ignores edge weights.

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
let paths = graph.allPaths(from: source, to: destination, using: .dfs())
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

Uses the **Advanced** trait.

Determine if two graphs are structurally identical.

### VF2 Algorithm

**Best for:** Practical isomorphism testing

```swift
let isomorphic = graph1.isIsomorphic(to: graph2, using: .vf2())
```

**Characteristics:**
- **Time Complexity:** O(V! × V²) worst case, much better in practice
- **Space Complexity:** O(V)
- **Strategy:** State space search with pruning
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

**Use when:**
- Graphs are often not isomorphic, which refinement alone can show
- Vertices differ in their degrees or neighborhoods

## Random Graph Generation

Uses the **Generation** trait.

Generate random graphs with specific properties.

### Erdős-Rényi Model

**Best for:** Random graphs

```swift
let graph = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .erdosRenyi(edgeProbability: 0.1)
)
```

**Characteristics:**
- **Each edge:** Independent probability
- **Simple:** Easy to analyze
- **Properties:** Predictable average degree

**Use when:**
- Testing algorithms
- Theoretical analysis
- Baseline comparisons

### Barabási-Albert Model

**Best for:** Scale-free networks

```swift
let graph = AdjacencyList.randomGraph(
    vertexCount: 100,
    using: .barabasiAlbert(averageDegree: 3)
)
```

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

Uses the **Advanced** trait.

Find complete subgraphs.

### Bron-Kerbosch Algorithm

**Best for:** Finding maximal cliques

```swift
let cliques = graph.findCliques(using: .bronKerbosch())
```

For a group of at least four that includes a particular member, start with that member and search only among its neighbors. The search skips branches too small to qualify.

```swift
let groups = graph.maximalCliques(using: .bronKerbosch().containing(member).minimumSize(4))
let examples = Array(groups.prefix(3))
```

Chain `containing` for several required members. Use the same strategy with `findCliques(using:)` to collect the complete result.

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
let communities = graph.detectCommunities(using: .louvain())
```

Use `.louvain().withResolution(1.5)` to adjust the modularity resolution for another run.

**Characteristics:**
- **Time Complexity:** O(V log V)
- **Space Complexity:** O(V + E)
- **Strategy:** Modularity optimization
- **Fast:** Handles millions of vertices
- **Hierarchical:** Produces dendrogram

**Use when:**
- Social networks
- Large graphs
- Need hierarchy of communities
- Most popular method

## Centrality Measures

Uses the **Analysis** trait.

Measure the importance or influence of vertices in a graph.

### Degree Centrality

**Best for:** Simple importance measure based on connections

```swift
let centrality = graph.centrality(using: .degree())
```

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
let rank = PageRankCentralityAlgorithm<AdjacencyList>(dampingFactor: 0.9).converging(to: 1e-8)
let global = articles.centrality(using: rank)
let local = try articles.centrality(using: rank.personalized(by: readership))
```

Eigenvector centrality also accepts `converging(to:)`. Use `.degree().unnormalized()` or `.betweenness().unnormalized()` for raw scores.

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

**Characteristics:**
- **Time Complexity:** O(V × E) for unweighted graphs
- **Space Complexity:** O(V)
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

Use the Analysis trait to compare outgoing distances. The default `.closeness()` counts hops. For travel times, supply a complete distance strategy. The following example also uses the Pathfinding trait.

```swift
let closeness = roads.centrality(using: .closeness(using: .dijkstra(weight: .value)))
let harmonic = roads.centrality(using: .harmonic(using: .bfs()))
let reach = roads.eccentricities(using: .dijkstra(weight: .value))
let radius = reach.radius
let diameter = reach.diameter
```

Closeness is the reciprocal of the mean distance to the other vertices. A missing destination or a zero total gives zero. Harmonic centrality sums reciprocals of positive distances. Unreachable and zero-cost destinations contribute zero. Use nonnegative finite distances for both measures.

Eccentricity is the greatest outgoing distance. It is infinite if any destination is unreachable. The radius is the smallest eccentricity and the diameter is the largest. Read both from one result to share the searches. Empty graphs have neither.

A work limit can leave reachable destinations unsettled. If that happens, `eccentricity(of:using:)` returns `nil`. A single incomplete search also leaves `eccentricities(using:)`, closeness and harmonic centrality without scores, and both radius and diameter are `nil`. A budget that lets the search finish gives the same results as an unlimited search.

### Eigenvector Centrality

**Best for:** Importance based on neighbors' importance

```swift
let centrality = graph.centrality(using: .eigenvector())
```

**Characteristics:**
- **Time Complexity:** O(k × (V + E)) where k is iterations until convergence
- **Space Complexity:** O(V)
- **Measures:** Recursive importance (important if connected to important vertices)
- **Requires:** BidirectionalGraph (needs incoming edges)

**Use when:**
- Social influence analysis
- Power structures
- Collaborative networks
- Recursive importance needed

## Planarity

Core algorithms. Generator examples use GraphFamilies.

Test whether a graph can be drawn in the plane without edge crossings, and compute embeddings and drawings when it can.

### Planarity Testing

Can three utilities each reach three houses without crossings? Use the GraphFamilies trait to build K₃,₃. Run this example with `swift run --traits GraphFamilies UtilityGraph`.

@Snippet(path: "Graphs/Snippets/UtilityGraph")

**Best for:** Deciding whether a graph is planar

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

**Characteristics:**
Both selectors use the Left–Right decision. Euler’s bound can reject dense graphs early. A graph
such as K₃,₃ passes the bound and still requires the full decision. Use `planarEmbedding()`
for a rotation system or obstruction, and a layout algorithm for drawing coordinates.

**Use when:**
- Circuit board / VLSI layout feasibility
- Graph drawing and visualization
- Detecting K5 / K3,3 minors

### Planar Embedding

**Best for:** Computing a combinatorial embedding (rotation system) or a non-planarity certificate

```swift
let result = graph.planarEmbedding()              // default: Left-Right
let result2 = graph.planarEmbedding(using: .leftRight())

switch result {
case .planar(let embedding):
    // Clockwise neighbor order around each vertex
    let order = embedding.neighbors(of: vertex)
    let faces = embedding.faces                    // boundary cycles, incl. outer face
case .nonPlanar(let kuratowski):
    // A K5 or K3,3 subdivision proving non-planarity
    print(kuratowski)
}
```

**Characteristics:**
- **Time Complexity:** O(V) (Left-Right)
- **Returns:** `.planar` with a rotation system, or `.nonPlanar` with a Kuratowski subgraph
- **Provides:** Face enumeration from the embedding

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

Compute a linear ordering of vertices to optimize downstream algorithms.

### Smallest-Last Ordering

**Best for:** Improving greedy graph coloring

```swift
let ordering = graph.orderVertices()                   // default: smallest-last
let ordering2 = graph.orderVertices(using: .smallestLastVertex())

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
let ordering = graph.orderVertices(using: .reverseCuthillMcKee())
let ordering2 = graph.orderVertices(using: .reverseCuthillMcKee())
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

Algorithms are synchronous, so cancelling a task has no effect on one that is running. Run it through
`withTaskCancellation` to let the cancellation stop it.

```swift
let ranking = Task {
    try network.withTaskCancellation { network in
        network.centrality(using: .betweenness())
    }
}
ranking.cancel()  // The task throws CancellationError soon after.
```

This works with every algorithm, including your own. The closure receives a view of the graph whose vertices and edges run
out once the task is cancelled. The function then throws instead of returning an incomplete result. Adapt a cost for the
original graph with `costFromBase`, as with other views. Return finished results from the closure, not lazy sequences that
read the view later.

## Algorithm Selection Guide

### By Problem Type

| Problem | Recommended Algorithm |
|---------|----------------------|
| Unweighted shortest path | BFS |
| Weighted shortest path | Dijkstra or A* |
| Repeated queries on large graph | Contraction Hierarchy |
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
| Connected components | DFS (standard), Union-Find (incremental) |
| Articulation points | Tarjan |
| All simple paths | All Paths (DFS) |
| Planarity testing | Left-Right |
| Planar layout | Chrobak-Payne straight-line drawing |
| Vertex ordering | Smallest-Last (coloring), Reverse Cuthill-McKee (bandwidth) |
| Vertex importance | Degree (fast), PageRank (link-based), Betweenness (bottlenecks) |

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
