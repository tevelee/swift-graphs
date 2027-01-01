<div align="center">

<img src=".github/assets/swift-graphs.svg" width="736" alt="Orange and red vertices trace a swift in a fading gray network">

# Swift Graphs

[![CI](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml/badge.svg)](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/tevelee/swift-graphs/branch/main/graph/badge.svg)](https://codecov.io/gh/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=swift-versions)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=platforms)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE.txt)

</div>

**An extensible library of graph types and algorithms for Swift.** Find shortest paths, resolve dependencies, and optimize assignments. Choose from built-in representations such as grids and adjacency lists, or use Swift protocols to bring the same algorithms to your own types.

[Install](#installation) · [Compare routes](#one-timetable-three-routes) · [Reuse results](#reuse-results-across-calls) · [API showcase](#api-showcase) · [Choose a graph](#choose-a-graph) · [Algorithm catalog](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md) · [API reference](https://swiftpackageindex.com/tevelee/swift-graphs/documentation/graphs)

## Quick start

How many rides from London to Rome? Give `InlineGraph` two pairs of station names. Each pair is a one-way connection.

```swift
import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.shortestDistance(from: "London", to: "Rome", using: .bfs()) {
    print(rides)  // 2
}
```

<!-- Snippets/QuickStart.swift · swift run QuickStart -->

## Choose a graph

Pick a representation that fits your data. Follow a link to see it in a runnable example.

| Your data | Graph type | Example call |
| --- | --- | --- |
| [Train services](#one-timetable-three-routes) | `InlineGraph` | `trips.filterVertices { $0 != "Junction" }` |
| [A maze with walls](#navigate-a-maze) | `GridGraph` | `GridGraph.cells(in: map) { $0 != "#" }` |
| [A street map you edit](#build-a-street-map) | `AdjacencyList` | `streets.addEdge(from: home, to: park)` |
| [Roads with distances](#api-showcase) | `WeightedGraph` | `roads.shortestPath(from: "SF", to: "LA", weight: .value)` |
| [Module IDs and versions](#build-independent-modules-in-parallel) | `KeyedGraph` | `modules.reversed().reachableVertices(from: "Core")` |
| [A rule for legal moves](#change-one-letter-at-a-time) | `LazyIncidenceGraph` | `ladder.shortestPath(from: "cold", to: "warm")` |
| [Direct flight routes](#count-flights-or-routes) | `AdjacencyMatrix` | `routes.edge(from: origin, to: destination)` |
| [Workers and shifts](#assign-workers-to-shifts) | `BipartiteAdjacencyList` | `roster.maximumMatching(using: .hopcroftKarp())` |
| [All links between two groups](#graph-families-and-bipartite-matching) | `CompleteGraph` | `CompleteGraph(leftCount: 3, rightCount: 3).isPlanar()` |

Compare [identity, mutation and storage](Sources/Graphs/Graphs.docc/Concepts/ChoosingGraphType.md) and check [which algorithms work with each representation](Sources/Graphs/Graphs.docc/Concepts/GraphConcepts.md#when-to-use-which-protocol).

## Navigate a maze

**`GridGraph` turns rows of text into a map.** You decide which cells are walkable. The grid supplies the neighbors. With four directions and a unit cost per step, A* can use Manhattan distance to estimate the steps remaining.

```swift
import Graphs

let map = ["S..#..", "##.#..", "...#..", ".###.#", ".....E"]
let grid = GridGraph.cells(in: map) { $0 != "#" }
let goal = GridGraph.Vertex(x: 5, y: 4)
let route = grid.shortestPath(
    from: .init(x: 0, y: 0),
    to: goal,
    using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
)
if let route {
    print(route.edges.count)  // 13
}
```

The corners are nine steps apart on an empty board. The walls add four steps. The [TrailMap app](Examples/README.md#find-a-walk-around-blocked-cells) marks the shortest route with stars.

```text
Map        Shortest route
S..#..     S**#..
##.#..     ##*#..
...#..     ***#..
.###.#     *###.#
.....E     *****E
```

[Run A*](Snippets/GridRoute.swift) · `swift run --traits GridGraph,Pathfinding GridRoute`

[Draw your own maze](Examples/Sources/TrailMap/TrailMap.swift) · `swift run --package-path Examples TrailMap 'S#E' '...'`

## Build a street map

**`AdjacencyList` manages vertices and edges for you**, assigning each one an ID. Define your own typed properties to store a landmark’s coordinates on a vertex or a street’s name and travel time on an edge.

```swift
import Graphs

enum Minutes: EdgeProperty {
    static let defaultValue: UInt = 1
}

enum Name: EdgeProperty {
    static let defaultValue = "Unnamed street"
}

extension EdgePropertyValues {
    var name: String {
        get { self[Name.self] }
        set { self[Name.self] = newValue }
    }

    var minutes: UInt {
        get { self[Minutes.self] }
        set { self[Minutes.self] = newValue }
    }
}

var streets = AdjacencyList()
let home = streets.addVertex()
let park = streets.addVertex()
let school = streets.addVertex()

streets.addEdge(from: home, to: school) {
    $0.name = "High Street"
    $0.minutes = 8
}
streets.addEdge(from: home, to: park) {
    $0.name = "Oak Lane"
    $0.minutes = 3
}
streets.addEdge(from: park, to: school) { $0.name = "Park Walk" }

let route = streets.shortestPath(from: home, to: school, weight: .property(\.minutes))
if let route {
    let names = route.edges.map(streets.edgeMap(of: \.name))
    let minutes = route.total(using: streets.edgeMap(of: \.minutes))
    print(names.joined(separator: " → "))  // Oak Lane → Park Walk
    print(minutes)  // 4
}
```

High Street takes eight minutes. **Oak Lane → Park Walk** takes four because Park Walk uses the one-minute default. Pass `\.minutes` to choose the fastest route, then read `.name` on each edge to print directions.

**[Property maps](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md)** let algorithms look up values by vertex or edge ID. You can store travel times on the graph, read them from an external dictionary, or compute them on demand. A mutable property map also lets an algorithm write results, such as distances, directly into your own storage.

[Run the street map](Snippets/EdgeMinutes.swift) · [Combine fares and fees](Snippets/FareMaps.swift) · [Generate field accessors](Macros/README.md) · [Save the graph and its properties](#custom-properties-and-serialization)

## One timetable, three routes

You’re heading to the airport. **Go direct, save 20 minutes, or pay half the fare?** On [the same timetable](Snippets/TrainCosts.swift), only the `weight` argument changes.

```swift
let fewest = trips.shortestPath(from: "Center", to: "Airport")
let fastest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.minutes))
let cheapest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.fare))
```

| Goal | Route | Time | Fare |
| --- | --- | ---: | ---: |
| Fewest rides | Center → Airport | 45 min | $8 |
| Fastest | Center → Junction → Airport | **25 min** | $12 |
| Cheapest | Center → Harbor → Airport | 55 min | **$4** |

### Use your own edge type

**`InlineGraph` can use your own values as edges.** Give each train a source and a destination through `EdgeProtocol`. The other fields are yours. Put this timetable above the three calls or run `swift run TrainCosts`.

```swift
import Graphs

struct Train: EdgeProtocol {
    let source, destination: String
    let minutes, fare: UInt
}

let trips = InlineGraph(edges: [
    Train(source: "Center", destination: "Airport", minutes: 45, fare: 8),
    Train(source: "Center", destination: "Junction", minutes: 10, fare: 5),
    Train(source: "Junction", destination: "Airport", minutes: 15, fare: 7),
    Train(source: "Center", destination: "Harbor", minutes: 30, fare: 2),
    Train(source: "Harbor", destination: "Airport", minutes: 25, fare: 2),
])
```

Without a weight, `shortestPath` uses breadth-first search. Pass a nonnegative cost and it uses Dijkstra. Both fields are `UInt`, so the compiler can guarantee that neither is negative. The path gives you the stations **and the original trains**.

```swift
if let fastest {
    print(fastest.vertices.joined(separator: " → "))  // Center → Junction → Airport
    print(fastest.total(using: trips.edgeMap(\.minutes)))  // 25
}
```

### Close a station and watch the search

Junction closes for the weekend. Filter it out for this query, then attach an observer to see which stops Dijkstra examines.

```swift
let weekend = trips.filterVertices { $0 != "Junction" }
let minutes = weekend.shortestDistance(
    from: "Center",
    to: "Airport",
    using: .dijkstra(weight: .edge(\.minutes))
        .observing(.vertexExamined) { print($0) }
)
if let minutes { print(minutes) }  // 45
```

The observer prints `Center`, `Harbor`, then `Airport`. The direct train wins. The original timetable still includes Junction.

[More ways to read costs](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md#choose-a-cost-by-where-the-data-lives) · [Observe algorithm events](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md)

## Stop after the first matches

Suppose you want two routes with the fewest stops that avoid a particular
station. If every shortest route uses that station, you want an empty list.
Use `graph.lazy` to reconstruct tied routes until two pass the filter.

```swift
import Graphs

let routes = InlineGraph(edges: [
    ("Home", "Bridge"), ("Bridge", "Park"),
    ("Home", "Market"), ("Market", "Park"),
    ("Home", "Pier"), ("Pier", "Park")
])
let choices = routes.lazy.allShortestPaths(from: "Home", to: "Park")
    .filter { !$0.vertices.contains("Bridge") }
    .map(\.vertices)
    .prefix(2)
let trips = Array(choices)
precondition(trips.count == 2)
```

The first request still runs BFS through the destination level. Further
requests reuse that search. [Choose a lazy query](Sources/Graphs/Graphs.docc/Concepts/LazyQueries.md)
for tied routes, components, maximal cliques or all-pairs rows.
[Trace the work behind each result](Sources/Graphs/Graphs.docc/Concepts/UnderstandingLaziness.md)
or run [`swift run LazyDemand`](Snippets/LazyDemand.swift) on a graph with 256 tied routes.

## Reuse results across calls

A passenger asks about Junction, then the airport. Keep a single Dijkstra search and let each request advance it as far as necessary.

```swift
let routes = trips.search(from: "Center", using: .dijkstra(weight: .edge(\.minutes)))
    .settledPaths()

let junction = routes.distance(to: "Junction")  // 10
let settled = routes.hasReached("Airport")     // false
let airport = routes.distance(to: "Airport")    // 25
```

The distance and predecessor edges are now saved. Use `routes.path(to: "Airport")` to reconstruct a route. If the same routes appear on screen repeatedly, keep the completed paths too.

```swift
let paths = routes.paths().memoized(capacity: 8)
let first = paths["Airport"]
let again = paths["Airport"]  // Reuses the vertex and edge arrays.
```

For a departures board covering every stop, prefer `shortestPaths(from:using:)` up front. Keep the timetable stable while using saved results. [Run the example](Snippets/ReuseRoutes.swift) or [compare cache lifetimes and invalidation](Sources/Graphs/Graphs.docc/Concepts/ReusingResults.md).

When every trip ends at the airport, [index arrivals and search backward](Snippets/AirportShuttles.swift) with `swift run AirportShuttles`. One search finds the fewest rides from every stop that can reach the airport.

Save a search with `trips.shortestPaths(from: "Center", weight: .edge(\.minutes))`.
Read `path(to:)` and `shortestPath(where:)` from the same result. If you also make `Train` conform to `Equatable`, you can call `tree()` on it.
[Run the example with one predecessor or every tied route](Snippets/BoundRoutes.swift).

When the origin varies too, [save a table for all origins](Snippets/BoundTable.swift).
For example, `let table = trips.shortestPathsForAllPairs(repeating: .bfs())`
saves hop counts and predecessor edges for every origin. Use
`table.shortestPaths(from: "Center")?.path(to: "Airport")` to read a route without another search.

### Which station gets you there fastest?

Suppose you can start at Junction or Harbor. For one trip, ask for a path from either station. The path’s `source` tells you where to board.

```swift
let stations = ["Junction", "Harbor"]
let byTime = Dijkstra<InlineGraph<String, Train>, UInt>(weight: .edge(\.minutes))
let trip = trips.shortestPath(fromAnyOf: stations, to: "Airport", using: byTime)
let departure = trip?.source  // Junction
```

For a distance alone, omit the cost to count rides. Pass a weight to minimize minutes or choose a strategy explicitly.

```swift
let rides = trips.shortestDistance(fromAnyOf: stations, to: "Airport")                         // 1
let minutes = trips.shortestDistance(fromAnyOf: stations, to: "Airport", weight: .edge(\.minutes))  // 15
let hops = trips.shortestDistances(fromAnyOf: stations, using: .bfs())
```

For a list of destinations, keep one search. You can read the winning station and travel time without building a path.

```swift
let nearest = trips.search(fromAnyOf: stations, using: byTime).settledPaths()
let station = nearest.origin(of: "Airport")     // Junction
let duration = nearest.distance(to: "Airport")  // 15
```

Pass `stations` to each query to use the same starting points. Reusing `byTime` shares the cost rule. Reusing `nearest` shares the work. [Compare tied routes and count trips with the fewest stops](Snippets/NearestStations.swift).

[Find nearby chargers, minimize a detour and choose a meeting point](Snippets/RouteQueries.swift) with retained searches. Run `swift run RouteQueries`.

## API showcase

**Which way would you drive from San Francisco to Denver?** The highlighted route saves 15 miles over the route with the fewest stops. Every route shares the same bottleneck. The numbers on the roads are miles.

```mermaid
flowchart LR
    SF([SF]) -->|380| LA([LA])
    SF -->|570| V([Vegas])
    LA -->|120| SD([San Diego])
    LA -->|270| V
    SD -->|355| P([Phoenix])
    V -->|300| P
    P -->|600| D([Denver])
    linkStyle 0,2,4,6 stroke:#0d9488,stroke-width:3px
```

[Traversal and views](#traversal-and-views) · [Shortest paths](#shortest-paths-and-alternatives) · [Connectivity](#connectivity-and-dependencies) · [Spanning trees and flow](#spanning-trees-cuts-and-flow) · [Network analysis](#coloring-cliques-and-centrality) · [Graph models](#graph-models-and-products)

[Run the full network](Snippets/CityNetwork.swift) with `swift run --traits Full CityNetwork`. **`WeightedGraph` uses city names as vertex IDs.** Each one-way road stores its length in miles. The examples below share this network.

```swift
import Graphs

typealias Network = WeightedGraph<String, UInt>
let roads = Network {
    ("SF", "LA", 380)
    ("SF", "Vegas", 570)
    ("LA", "San Diego", 120)
    ("LA", "Vegas", 270)
    ("San Diego", "Phoenix", 355)
    ("Vegas", "Phoenix", 300)
    ("Phoenix", "Denver", 600)
}

let miles = CostDefinition<Network, UInt>.value
```

### Traversal and views

Use `traverse` for the whole result or `search` to consume visits as you go. A view lets you change direction, close a city, or limit the length of each leg without editing the original graph.

```swift
// Traversal and lazy search
let breadth = roads.traverse(from: "SF", using: .bfs())
let depth = roads.traverse(from: "SF", using: .dfs(order: .postorder))
let bestFirst = roads.traverse(from: "SF", using: .bestFirst(heuristic: .uniform(0)))
let nearby = roads.traverse(from: "SF", using: .dfs().withinDepth(2, revisiting: .whenShallower))
let deepening = roads.traverse(from: "SF", using: .iterativelyDeepeningDFS(maxDepth: 5))
print(breadth.vertices)  // ["SF", "LA", "Vegas", "San Diego", "Phoenix", "Denver"]

for visit in roads.search(from: "SF", using: .bfs()).prefix(3) {
    print(visit.currentVertex)  // SF, LA, Vegas
}

// Views and reachability
let inbound = roads.reversed()
let twoWay = roads.undirected()
let open = roads.filterVertices { $0 != "Vegas" }
let shortLegs = roads.filterEdges { roads[$0] <= 400 }
print(inbound.reachableVertices(from: "Denver").count)  // 6
print(twoWay.isConnected())  // true
```

Every city can reach Denver, including Denver itself. A route follows the arrows, while `isConnected()` ignores direction. Use `reversed()` to trace incoming roads or `undirected()` to travel either way along one stored link. See [the one-way street example](Snippets/OneWayStreet.swift).

[Compare parallel roads](Snippets/ParallelRoads.swift) with `swift run ParallelRoads` to see when two roads share a property key and when each can have its own toll.

A shortest path can answer three more questions. [Select its stops, its exact edges, or a spanning subgraph](Snippets/RouteSubgraphs.swift) with `swift run RouteSubgraphs`. [Bound an implicit graph and inspect the cut](Snippets/FiniteSelection.swift) with `swift run FiniteSelection`. The [subgraph guide](Sources/Graphs/Graphs.docc/Concepts/Subgraphs.md) explains edge identity, ordering and costs.

### Revisit a room after collecting a key

A locked door makes the same room worth visiting twice. [Expand the graph with a key flag](Snippets/LockedDoor.swift) and use ordinary BFS to find the shortest way out.

```swift
let rooms = InlineGraph(edges: [("Hall", "Exit"), ("Hall", "Key"), ("Key", "Hall")])
let maze = rooms.expanded(initialState: false) { hasKey, edge in
    if edge.destination == "Exit" && !hasKey { return nil }
    return hasKey || edge.destination == "Key"
}
let route = maze.shortestPath(from: maze.start(at: "Hall"), until: { $0.vertex == "Exit" }, using: .bfs())
let stops = route?.vertices.map(\.vertex)  // Hall → Key → Hall → Exit
```

### Search for a condition

You need a charging station, and the roads into Vegas are closed. Pass a predicate in place of a fixed destination. Breadth-first search finds an available charger in the fewest hops.

```swift
let chargers: Set = ["Vegas", "San Diego"]
let chargingStop = roads.shortestPath(
    from: "SF",
    until: chargers.contains,
    using: .bfs().allowingTraversal { _, city in city != "Vegas" }
)
if let chargingStop {
    print(chargingStop.vertices)  // ["SF", "LA", "San Diego"]
}
```

### Shortest paths and alternatives

The route with the fewest stops goes through Vegas. The shortest route adds a stop and saves 15 miles. Yen’s algorithm returns all three options in order.

```swift
// One destination
let fewestStops = roads.shortestPath(from: "SF", to: "Denver")
let shortest = roads.shortestPath(from: "SF", to: "Denver", weight: miles)
let distance = roads.shortestDistance(from: "SF", to: "Denver", weight: miles)
let bidirectional = roads.shortestPath(
    from: "SF",
    to: "Denver",
    using: .bidirectionalDijkstra(weight: miles)
)
let options = roads.kShortestPaths(from: "SF", to: "Denver", k: 3, using: .yen(weight: miles))

for route in options {
    print(route.vertices.joined(separator: " → "), route.edges.reduce(0) { $0 + roads[$1] })
}
```

```text
SF → LA → San Diego → Phoenix → Denver 1455
SF → Vegas → Phoenix → Denver 1470
SF → LA → Vegas → Phoenix → Denver 1550
```

If you don't know how many alternatives you'll need, [iterate over routes in cost order](Snippets/LazyResults.swift). Yen keeps its candidates between requests. The search stops as soon as a route avoids LA.

```swift
let ranked = roads.allPaths(from: "SF", to: "Denver", using: .yen(weight: miles))
let viaVegas = ranked.first { !$0.vertices.contains("LA") }
```

For several trips from San Francisco, save the search result and reconstruct each path. For repeated queries between different cities, build a contraction hierarchy once. A strategy called without `weight:` reads the stored edge value, so `.dijkstra()` here is `.dijkstra(weight: miles)`.

```swift
// Reuse a search or preprocess the network
let fromSF = roads.shortestPaths(from: "SF", weight: miles)
let distances = roads.shortestDistances(from: "SF", using: .dijkstra())
if let trip = fromSF.path(to: "Phoenix") {
    print(trip.vertices)  // ["SF", "LA", "San Diego", "Phoenix"]
}

let index = roads.contractionHierarchy(weight: miles)
let toDenver = index.shortestPath(from: "SF", to: "Denver")
let toPhoenix = index.shortestPath(from: "LA", to: "Phoenix")
```

Suppose a toll costs one cent per mile with a 150-cent credit on each leg. The 120-mile road from LA to San Diego now has a negative cost. Bellman–Ford and SPFA support signed costs. Johnson and Floyd–Warshall compute distances for all pairs.

```swift
// Signed costs and all-pairs queries
let tolls = CostDefinition<Network, Int>.value { Int($0) - 150 }
let cheapest = roads.shortestPath(from: "SF", to: "Denver", using: .bellmanFord(weight: tolls))
let prices = roads.shortestPaths(from: "SF", using: .spfa(weight: tolls))
let sparse = roads.shortestPathsForAllPairs(using: .johnson(weight: tolls))
let dense = roads.shortestPathsForAllPairs(using: .floydWarshall(weight: tolls))
print(sparse.hasPath(from: "Denver", to: "SF"))  // false
```

### Plan a delivery round

In which order should the van visit its customers? For up to 12 stops the answer is the best one. Longer lists get a good one. Here’s the [complete example](Snippets/DeliveryRound.swift).

```swift
let round = streets.shortestRoute(from: "Depot", to: "Depot", visiting: customers, weight: .value)
print(round?.stops ?? [], round?.cost ?? 0)
```

### Choose a route when priorities compete

A faster train can cost more. Ask for the routes where improving either time or fare would make the other worse. On Swift 6.2 and later, add `traits: [.defaults, "Routing"]` to your package dependency.

```swift
let options = trains.paretoPaths(
    from: "Home", to: "Office",
    using: .multiObjectiveDijkstra(minimizing: .value, fare)
)

for trip in options.prefix(3) {
    print(trip.path.vertices, trip.costs)
}
```

[Plan a connection and handle a closure](Snippets/AdvancedRouting.swift) with `swift run --traits Routing AdvancedRouting`. [Route carts through a warehouse](Snippets/WarehouseRoutes.swift) with `swift run --traits GridGraph,Routing WarehouseRoutes` to compare grid edges, free movement and coordinated schedules.

[Run the train example](Snippets/RouteStrategies.swift) with `swift run --traits Routing RouteStrategies`. It also uses landmarks for A*, repairs a route when the express service closes, and shares one search across passengers heading to the nearest stop. [Compare the search objectives and their guarantees](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md#choose-an-objective-and-a-search-lifetime).

### Connectivity and dependencies

The cities form one weak component when you ignore directions. Each city is a separate strong component because the one-way roads allow no round trips. Treat the roads as two-way links to find the one bridge that keeps Denver connected.

```swift
// Components and points of failure
let regions = roads.connectedComponents(using: .unionFind())
let clusters = roads.connectedComponents(using: .dfs())
let roundTrips = roads.stronglyConnectedComponents(using: .tarjan())
let kosaraju = roads.stronglyConnectedComponents(using: .kosaraju())
let critical = twoWay.articulationPoints(using: .tarjan())
print(regions.componentCount, roundTrips.componentCount)  // 1 6
print(critical.cutVertices.sorted(), critical.bridges.count)  // ["Phoenix"] 1

// Structure and dependencies
print(roads.isCyclic(), roads.isTree(), roads.isBipartite())  // false false false
let order = roads.topologicalSort(using: .kahn())
let postorder = roads.topologicalSort(using: .dfs())
let batches = roads.topologicalGenerations()
let reduced = roads.transitiveReduction()
let condensed = roads.condensation()
let longest = roads.longestPath(from: "SF", to: "Denver", weight: miles)
if let count = roads.pathCount(from: "SF", to: "Denver") { print(count) }  // 3
```

### Spanning trees, cuts and flow

How many miles of cable would connect all six cities along these roads? A minimum spanning tree answers that question. Giving each link a weight of one in the minimum cut counts how many links you would need to remove to split the network.

```swift
// Spanning trees and global minimum cut
let tree = roads.minimumSpanningTree(using: .kruskal(weight: miles))!
let prim = roads.minimumSpanningTree(using: .prim(weight: miles))!
let boruvka = roads.minimumSpanningTree(using: .boruvka(weight: miles))!
let cut = roads.minimumCut(using: .stoerWagner(weight: .unit))
if let weight = tree.totalWeight { print(tree.edgeCount, weight) }  // 5 1670
if let cut { print(cut.cutWeight) }  // 1
```

Now give each road capacity for ten trucks per day. All traffic into Denver shares one final leg. The saved flow exposes the cut between SF and Denver, the saturated roads and the residual network. The `capacity:` shortcut selects Edmonds–Karp. The maximum flow is ten trucks, and the cheapest way to send four trucks uses 5,820 truck-miles.

```swift
// Flow and shipping costs
let capacity = CostDefinition<Network, Int>.uniform(10)
let trucks = roads.maximumFlow(from: "SF", to: "Denver", using: .dinic(capacity: capacity))
let edmondsKarp = roads.maximumFlow(from: "SF", to: "Denver", capacity: capacity)
let fordFulkerson = roads.maximumFlow(from: "SF", to: "Denver", using: .fordFulkerson(capacity: capacity))
let bottleneck = trucks.minimumCut
let saturated = trucks.saturatedEdges(in: roads)
let residual = trucks.residualGraph(in: roads)
print(trucks.flowValue, bottleneck.cutEdges.count)  // 10 1

let shipment = roads.minimumCostFlow(from: "SF", to: "Denver",
    capacity: capacity,
    unitCost: .value { Int($0) },
    demand: 4
)
print(shipment.flowValue, shipment.totalCost)  // 4 5820
```

### Coloring, cliques and centrality

Assign different colors to neighboring cities, find groups where every pair has a direct link, or rank cities by how often they lie on shortest paths. For a depot location, compare how far each city is from its most distant destination. The cities with the smallest such distance form the center.

```swift
// Coloring, cliques and communities
let colors = roads.coloring(using: .dsatur())
let greedy = roads.coloring(using: .greedy())
let welshPowell = roads.coloring(using: .welshPowell())
let groups = twoWay.cliques(using: .bronKerbosch())
let communities = twoWay.communities(using: .louvain())
print(colors.colorCount, colors.isProper)  // 3 true
print(groups.maximumCliqueSize)  // 3

// Centrality
let degree = roads.centrality(using: .degree())
let rank = roads.centrality(using: .pageRank(dampingFactor: 0.85))
let through = roads.centrality(using: .betweenness())
let closeness = roads.centrality(using: .closeness())
let influence = twoWay.centrality(using: .eigenvector())
if let hub = through.mostCentralVertex() { print(hub) }  // Phoenix

// Which cities can reach every other city in at most two legs?
let reach = twoWay.eccentricities(using: .bfs())
print(reach.center.sorted())  // ["Phoenix", "San Diego", "Vegas"]
```

## Graph models and products

[Run the graph models](Snippets/GraphModels.swift) with `swift run --traits Full GraphModels`. Start with a familiar graph, combine it with another one, then use the same search APIs on the result.

[Families and matching](#graph-families-and-bipartite-matching) · [Trees](#query-a-hierarchy) · [Products](#graph-products) · [Tours](#eulerian-and-hamiltonian-tours) · [Isomorphism](#isomorphism-and-random-graphs) · [Custom properties and JSON](#custom-properties-and-serialization) · [Lists and matrices](#count-flights-or-routes)

### Graph families and bipartite matching

Can you connect each of three houses to all three utilities without crossing any lines? `CompleteGraph(leftCount: 3, rightCount: 3)` gives you K₃,₃. For algorithms that need to know the two partitions, use `CompleteBipartiteGraph`.

```swift
import Graphs

// Graph families
let complete = CompleteGraph(vertexCount: 5)
let utilities = CompleteGraph(leftCount: 3, rightCount: 3)
let line = PathGraph(vertexCount: 3)
let ring = CycleGraph(vertexCount: 6)
let star = StarGraph(leafCount: 4)
let wheel = WheelGraph(spokeCount: 5)
let ladder = LadderGraph(rungCount: 4)
let cube = HypercubeGraph(dimension: 3)
let petersen = PetersenGraph()
print(utilities.vertexCount, utilities.edgeCount, utilities.isPlanar())  // 6 9 false

// Matching across two partitions
let shifts = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
let staffed = shifts.maximumMatching(using: .hopcroftKarp())
print(staffed.matchingSize)  // 3
```

[Try just the planarity test](Snippets/UtilityGraph.swift) with `swift run --traits GraphFamilies,Planarity UtilityGraph`.

### Query trees and forests

[Keep a spanning forest without choosing roots](Snippets/SpanningForest.swift) with `swift run --traits Optimization SpanningForest`.
The tree query returns nil when the roads are disconnected. The forest keeps every component, including isolated stations.

```swift
let forest = roads.minimumSpanningForest(weight: .value)
if let weight = forest.totalWeight { print(forest.treeCount, weight) }

let tree = roads.minimumSpanningTree(weight: .value)
let trip = tree?.path(from: "C", to: "A")
let hierarchy = tree?.rooted(at: "B")
```

[Compare three trees on the same network](Sources/Graphs/Graphs.docc/Concepts/ProducingTrees.md) with `swift run --enable-all-traits ThreeTrees`. Try [a bounded search on an infinite graph](Snippets/DiscoveryTree.swift) with `swift run DiscoveryTree`.

```swift
let routes = roads.searchTree(from: "S", using: .bfs())
let route = routes?.path(to: "C")
let branch = routes?.subtree(rootedAt: "A")
```

For weighted routes, `roads.searchTree(from: "S", using: .dijkstra(weight: .value))` keeps the final incoming edge of each settled vertex. [Compare expansion and cost limits](Snippets/SettledTree.swift) with `swift run SettledTree`.

[Explore a lazy tree](Snippets/LazyHierarchy.swift) with `swift run LazyHierarchy`. Supply a root and a child function, then limit breadth-first search to seven discoveries.
For repeated subtree and ancestor queries, index just the levels you need.

```swift
let binary = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let tree = binary.indexed(throughDepth: 3)
let branch = tree.subtree(rootedAt: 3)!
print(branch.vertexCount)                            // 7
print(tree.lowestCommonAncestor(of: 12, and: 14)!)  // 3
```

[Run the hierarchy example](Snippets/IndexHierarchy.swift) or [minimize total hops across a network](Snippets/TreeDistances.swift).
The [tree guide](Sources/Graphs/Graphs.docc/Concepts/RootedTrees.md) covers checked rooting, subtree aggregation and repeated ancestor queries.

[Find the stops every route requires](Snippets/RequiredStops.swift) with `swift run RequiredStops`.
The subtree at a stop shows which destinations become unreachable when it closes.

```swift
let required = routes.dominatorTree(from: "Entrance")
let affected = required?.subtree(rootedAt: "Hall")
```

### Graph products

Combine two three-vertex paths. The Cartesian product allows a step in one coordinate at a time. The tensor product moves in both. The strong product allows either move, so a diagonal shortcut halves the trip. The lexicographic product replaces each vertex in the first path with a copy of the second path.

```swift
// Lazy graph products
let grid = line.cartesianProduct(with: line)
let diagonal = line.tensorProduct(with: line)
let both = line.strongProduct(with: line)
let blocks = line.lexicographicProduct(with: line)

let start = Pair(0, 0)
let goal = Pair(2, 2)
if let walk = grid.shortestPath(from: start, to: goal),
    let shortcut = both.shortestPath(from: start, to: goal)
{
    print(walk.edges.count, shortcut.edges.count)  // 4 2
}
```

### Eulerian and Hamiltonian tours

An Eulerian tour uses every edge once. A Hamiltonian tour visits every vertex once before returning to the start. A directed ring has both. Core includes the Eulerian eligibility checks. Enable Tours to construct either tour.

```swift
// Visit every edge or every vertex
let trail = ring.eulerianPath(using: .hierholzer())
let circuit = ring.eulerianCycle(using: .hierholzer())
let tour = ring.hamiltonianPath(from: 0, to: 5, using: .backtracking())
let loop = ring.hamiltonianCycle(using: .heuristic())
print(ring.hasEulerianPath(), ring.hasEulerianCycle())  // true true
```

### Isomorphism and random graphs

Find the vertex correspondence between two graphs, or generate a network from a probability model.

```swift
// Compare graphs with different vertex labels
let abc = InlineGraph(edges: [("A", "B"), ("B", "C")])
let xyz = InlineGraph(edges: [("X", "Y"), ("Y", "Z")])
print(abc.isIsomorphic(to: xyz, using: .vf2()))  // true
let mapping = abc.findIsomorphism(to: xyz, using: .weisfeilerLehman())
if let middle = mapping?["B"] { print(middle) }  // Y

// Random networks
let random = AdjacencyList.randomGraph(vertexCount: 50, using: .erdosRenyi(edgeProbability: 0.1))
let scaleFree = AdjacencyList.randomGraph(vertexCount: 50, using: .barabasiAlbert(edgesPerVertex: 3))
let smallWorld = AdjacencyList.randomGraph(
    vertexCount: 50,
    using: .wattsStrogatz(averageDegree: 4, rewiringProbability: 0.1)
)
```

### Custom properties and serialization

When the graph allocates IDs, store your data under typed property keys. Select the properties to keep when writing and reading JSON. The formatter also supports `.dot()` and `.graphML()`.

```swift
// Custom properties
enum City: VertexProperty, SerializableProperty { static let defaultValue = "" }
enum Miles: EdgeProperty, SerializableProperty { static let defaultValue: UInt = 0 }

var cities = AdjacencyList()
let sf = cities.addVertex { $0[City.self] = "San Francisco" }
let la = cities.addVertex { $0[City.self] = "Los Angeles" }
cities.addEdge(from: sf, to: la) { $0[Miles.self] = 380 }
print(cities[la][City.self])  // Los Angeles

// Save and restore properties
let formatter = GraphFormatter()
let json = try formatter.string(
    from: cities,
    using: .json(),
    vertexProperties: [City.self],
    edgeProperties: [Miles.self]
)
var copy = AdjacencyList()
try formatter.read(
    json,
    using: .json(),
    into: &copy,
    vertexProperties: [City.self],
    edgeProperties: [Miles.self]
)
print(copy.edges().map { copy[$0][Miles.self] })  // [380]
```

`WeightedGraph` and `KeyedGraph` store their values directly, so there are no properties to list. The formatter saves the values and restores the graph under the same keys.

```swift
let routes = WeightedGraph<String, UInt> { ("San Francisco", "Los Angeles", 380) }
let saved = try formatter.string(from: routes, using: .json())

var restored = WeightedGraph<String, UInt>()
try formatter.read(saved, using: .json(), into: &restored)
print(restored.edges().map { restored[$0] })  // [380]
```

### Count flights or routes

Two flights leave the same airport for the same hub. An `AdjacencyList` keeps both departures. An `AdjacencyMatrix` stores a single connection for each ordered pair. It gives you fast direct lookups on a dense network, at the cost of quadratic storage.

```swift
import Graphs

var flights = AdjacencyList()
let home = flights.addVertex()
let hub = flights.addVertex()
flights.addEdge(from: home, to: hub)
flights.addEdge(from: home, to: hub)
print(flights.outDegree(of: home))  // 2

var routes = AdjacencyMatrix()
let origin = routes.addVertex()
let destination = routes.addVertex()
routes.addEdge(from: origin, to: destination)
routes.addEdge(from: origin, to: destination)
print(routes.outDegree(of: origin))  // 1
print(routes.edge(from: origin, to: destination) != nil)  // true
```

[Compare both representations](Snippets/ParallelFlights.swift) · `swift run ParallelFlights`

## Puzzles, build tools and matching

### Solve Advent of Code with one clique search

Which computers are all connected to each other? In [Advent of Code 2024, Day 23](https://adventofcode.com/2024/day/23), each cable gives you a pair of names. The [LANParty app](Examples/Sources/LANParty/LANParty.swift) feeds those pairs to `InlineGraph(edges: links).cliques()` and uses the result twice.

- **Part 1** counts distinct triangles containing a computer whose name starts with `t`, including triangles inside larger cliques.
- **Part 2** uses `maximumCliques` to find the largest party and sorts its names to get the password.

Try the [five-computer demo](Examples/README.md#solve-lan-party) or pass a path to your own puzzle input.

```sh
swift run --package-path Examples LANParty
```

### Change one letter at a time

Can you turn **cold** into **warm** in four moves? Each move changes one letter and must produce another four-letter word in the list. `LazyIncidenceGraph` asks for neighbors only when the search needs them.

```swift
import Graphs

let words = ["cold", "gold", "cord", "bold", "ward", "warm", "card"]
let ladder = LazyIncidenceGraph { (word: String) in
    words.filter { zip(word, $0).filter(!=).count == 1 }
}

if let path = ladder.shortestPath(from: "cold", to: "warm") {
    print(path.vertices.joined(separator: " → "))  // cold → cord → card → ward → warm
}
```

[`swift run WordLadder`](Snippets/WordLadder.swift)

### Build independent modules in parallel

Each pair points from a prerequisite to the module that needs it. Once Core finishes, UI and Network can build together. App waits for both.

```swift
import Graphs

let build = InlineGraph(edges: [
    ("Core", "UI"), ("Core", "Network"),
    ("UI", "App"), ("Network", "App"),
])

switch build.topologicalSort(using: .kahn()).generationsResult(in: build) {
case .generations(let batches):
    for batch in batches { print(batch.joined(separator: " + ")) }
case .cycle(let vertices):
    print("Dependency cycle", vertices.joined(separator: " → "))
}
```

```text
Core
UI + Network
App
```

Try adding `("App", "Core")` to see the cycle. The last vertex points back to the first. Use `topologicalGenerations()` if you only need the batches. If your edges point from a module to its imports, reverse the graph to see who depends on Core. Here’s the [complete rebuild example](Snippets/ModuleDependencies.swift).

```swift
import Graphs

struct Module { var version: Int }
var modules = KeyedGraph<String, Module, NoValue>()
modules["App"] = Module(version: 1)
modules["Core"] = Module(version: 4)
modules.addEdge(from: "App", to: "Core")
modules["Core"]?.version = 5
let affected = modules.reversed().reachableVertices(from: "Core")
print(affected.sorted())  // ["App", "Core"]
```

Need both a schedule and a simpler dependency diagram? [`swift run BuildOrder`](Snippets/BuildOrder.swift) shows how to reuse one topological order for the batches and the transitive reduction.

If the modules are already tangled, `edgesBreakingCycles()` finds [which imports to cut](Snippets/UntangleImports.swift).

[Compute dependency depths](Snippets/DependencyDepth.swift) with `swift run DependencyDepth`. One checked order supports the full build, a filtered build and a backward pass. [Read about directed acyclic graphs and trees](Sources/Graphs/Graphs.docc/Concepts/DirectedAcyclicGraphs.md).

A dependency chain can tie for the longest route. Which steps do **all** the winners share?

```swift
if let dag = network.acyclicView(),
   let critical = dag.longestPathSubgraph(from: "S", to: "T", weight: .value),
   let counts = critical.pathCounts(from: "S") {
    print(counts["T", default: 0])  // 2 longest routes
}
```

[Find the common steps](Snippets/CriticalPaths.swift) with `swift run CriticalPaths`.
[Propagate custom labels](Snippets/PropagatedLabels.swift) with `swift run PropagatedLabels` to count distinct dependents and calculate readiness times.
The [guide to ordered passes](Sources/Graphs/Graphs.docc/Concepts/TopologicalPropagation.md) explains when to use each operation and how to handle overflow.

### Pair up the whole group

Dee can only pair with Bo. Pairing Ana with Bo first leaves two people out. Edmonds’ blossom algorithm finds **two pairs** by matching Ana with Cam instead.

```swift
import Graphs

let friends = InlineGraph(edges: [("Ana", "Bo"), ("Bo", "Cam"), ("Cam", "Ana"), ("Bo", "Dee")])
let pairs = friends.maximumMatching(using: .blossom())
print(pairs.matchingSize)  // 2
if let partner = pairs.partner(of: "Ana") {
    print(partner)  // Cam
}
```

[`swift run --traits Optimization MatchFriends`](Snippets/MatchFriends.swift)

### Assign workers to shifts

**`BipartiteAdjacencyList` keeps two groups separate.** Put people on the left and shifts on the right. Each edge means someone is available. Ada can work either shift, but Ben can only work mornings.

```swift
import Graphs

var roster = BipartiteAdjacencyList()
let ada = roster.addVertex(to: .left)
let ben = roster.addVertex(to: .left)
let morning = roster.addVertex(to: .right)
let evening = roster.addVertex(to: .right)

roster.addEdge(from: ada, to: morning)
roster.addEdge(from: ada, to: evening)
roster.addEdge(from: ben, to: morning)

let plan = roster.maximumMatching(using: .hopcroftKarp())
let workers = [ada: "Ada", ben: "Ben"]
for (name, shift) in [("Morning", morning), ("Evening", evening)] {
    if let worker = plan.partner(of: shift), let person = workers[worker] {
        print(name, person)
    }
}
```

```text
Morning Ben
Evening Ada
```

[Run the assignment](Snippets/StaffShifts.swift) · `swift run --traits BipartiteGraph,Optimization StaffShifts`

The [ShiftPlanner app](Examples/README.md#assign-shifts-at-the-lowest-total-cost) also considers preferences. It fills as many shifts as possible, then minimizes the total preference cost.

## Installation

Upgrading an existing client? See the [migration guide](Sources/Graphs/Graphs.docc/Migration.md) for trait selection, renamed strategies and result changes. The [stability policy](Sources/Graphs/Graphs.docc/Stability.md) explains what each kind of release can change.

In Xcode, add `https://github.com/tevelee/swift-graphs.git` as a package dependency and select the **Graphs** product. With Swift Package Manager, add these entries to your package and target dependencies.

```swift
// Package dependencies
.package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.14.0"))
// Target dependencies
.product(name: "Graphs", package: "swift-graphs")
```

Before 1.0, a new minor version can change or remove API. `.upToNextMinor` accepts patch releases and leaves the next minor version for you to choose. In Xcode, select **Up to Next Minor Version**.

From 1.0, both `Graphs` and `GraphsSwiftUI` have a source compatibility guarantee. If you use `Routing`, `Tours`, `Cliques`, `Isomorphism` or `Generation`, keep the minor version pinned to review changes to [those families](Sources/Graphs/Graphs.docc/Stability.md#families-that-are-still-changing) before upgrading.

[Follow the getting started guide](Sources/Graphs/Graphs.docc/GettingStarted.md) for a complete package manifest.

## Using optional features

The default build includes `Pathfinding`, `Connectivity`, `Planarity` and `DerivedGraphs`. With a Swift 6.2 or newer manifest, you can request just the algorithms your app uses. For Dijkstra or A* without connectivity algorithms, choose `Pathfinding`.

```swift
.package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.14.0"), traits: ["Pathfinding"])
```

For unweighted routes and traversals alone, use `traits: []`. To add grids to the defaults, include `.defaults` alongside `"GridGraph"`.

```swift
.package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.14.0"), traits: [.defaults, "GridGraph"])
```

Select `["Full"]` for all features. Older Swift toolchains include everything. See the [trait list](Sources/Graphs/Graphs.docc/Concepts/Architecture.md#available-traits).

SwiftPM combines trait requests from packages that depend on Swift Graphs. If another package requests Full, your code can see those operations too. In a generic helper, [choose the graph protocols it needs](Sources/Graphs/Graphs.docc/Concepts/GraphConcepts.md#focus-code-completion-in-a-helper) to focus code completion.

If you ship a self-contained macOS executable, you can also [measure how much unused code the linker can remove](Benchmarks/README.md#reducing-the-size-of-a-standalone-executable).

## Graph diagrams in SwiftUI

Add the **GraphsSwiftUI** library product alongside **Graphs** to display a finite graph. Diagrams work with any trait selection, including an empty one.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct Pipeline: View {
    let jobs = InlineGraph(edges: [("Build", "Test"), ("Test", "Deploy")])

    var body: some View {
        GraphDiagram(jobs)
    }
}
```

[Try the interactive macOS app](Examples/README.md#explore-diagrams-on-macos) with `swift run --package-path Examples DiagramStudio`.

[Choose a layout, bind a selection, and style vertices and edges](Examples/GraphDiagrams.md). The diagram view requires iOS 16, Mac Catalyst 16, macOS 13, tvOS 16, watchOS 9 or visionOS 1.

## Supported platforms

Swift Graphs needs Swift 5.9 or newer.

| Platform | Support |
| --- | --- |
| macOS 10.15 and Linux | Supported. CI runs every test. |
| iOS 13, tvOS 13, watchOS 6, visionOS 1 | Supported. CI builds the library for devices and tests the same code on macOS. |
| Mac Catalyst 13 | Supported. CI tests the same code on macOS, but has no Mac Catalyst build. |
| Windows, Android, WebAssembly | Not supported yet. CI builds the library, but no tests run there. |

## Algorithms by trait

| Trait | What it adds |
| --- | --- |
| Core (always included) | BFS, DFS, unweighted routes, orbit, structural tests, views and cancellation |
| Pathfinding (default) | Dijkstra, A*, Bellman–Ford, Dial, SPFA, Johnson, Floyd–Warshall, Yen, contraction hierarchies and routes through several stops |
| Connectivity (default) | Components, articulation points, bridges, build order, critical path and transitive reduction |
| Planarity (default) | Planarity test, planar embedding and straight-line drawing |
| DerivedGraphs (default) | Graph products, complements and state expansion |
| Routing | Timetables, Pareto paths, anytime and incremental planning, landmarks and agent schedules. Enables Pathfinding. |
| Optimization | Spanning forests, flow, cuts, general and bipartite matching, assignment |
| Analysis | Coloring, vertex ordering, communities and centrality |
| Tours | Eulerian and Hamiltonian paths and cycles, Dirac and Ore conditions |
| Cliques | Maximal clique enumeration and collection with Bron–Kerbosch |
| Isomorphism | Graph comparison and vertex mappings with VF2 and Weisfeiler–Lehman |
| Generation | Random graph models |
| Serialization | DOT, GraphML and JSON readers and writers |

## Going further

- [Browse runnable recipes](Sources/Graphs/Graphs.docc/Recipes.md) or open the [example apps](Examples/README.md) in Xcode.
- [Choose a graph representation](Sources/Graphs/Graphs.docc/Concepts/ChoosingGraphType.md) and [compare storage backends](Sources/Graphs/Graphs.docc/Concepts/ChoosingStorageBackend.md).
- [Read and store edge costs](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md) or [observe an algorithm](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md).
- [Implement an algorithm](Sources/Graphs/Graphs.docc/Concepts/AddingAnAlgorithm.md) and try [one factory for two path queries](Snippets/CustomAlgorithm.swift) with `swift run CustomAlgorithm`.
- [Contribute to Swift Graphs](CONTRIBUTING.md) and look up terminology in the [glossary](GLOSSARY.md).

## License

MIT License - see [LICENSE](LICENSE.txt) file for details.

## Acknowledgments

- Inspired by the [Boost Graph Library](https://www.boost.org/doc/libs/1_82_0/libs/graph/doc/)
- Built with [Swift Collections](https://github.com/apple/swift-collections)

---

**Made with ❤️ for the Swift community**
