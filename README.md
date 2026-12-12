# Swift Graphs

[![CI](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml/badge.svg)](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/tevelee/swift-graphs/branch/main/graph/badge.svg)](https://codecov.io/gh/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=swift-versions)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=platforms)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE.txt)

**Graph algorithms for the Swift types you already use.** Turn pairs of values into routes, pick a cost with a key path, or describe the next move in a puzzle with a closure.

[Install](#installation) · [Compare routes](#one-timetable-three-routes) · [API showcase](#api-showcase) · [Choose a graph](#choose-a-graph) · [Algorithm catalog](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md) · [API reference](https://swiftpackageindex.com/tevelee/swift-graphs/documentation/graphs)

## Quick start

How many train rides does it take to get from London to Rome? Each pair is a one-way connection.

```swift
import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.unweightedDistance(from: "London", to: "Rome") {
    print(rides)  // 2
}
```

This example works with **0.8.0**. In the [current checkout](#using-optional-features), run [`swift run QuickStart`](Snippets/QuickStart.swift) and try the examples below.

## What can you do with a graph?

| Start with a question | Ask it in Swift |
| --- | --- |
| [How do I skip a closed station?](#close-a-station-and-watch-the-search) | `trips.filterVertices { $0 != "Junction" }` |
| [Which cells can I walk on?](#navigate-a-maze) | `GridGraph.cells(in: map) { $0 != "#" }` |
| [What if Core changes?](#build-independent-modules-in-parallel) | `modules.reversed().reachableVertices(from: "Core")` |
| [Which tasks can run together?](#build-independent-modules-in-parallel) | `build.topologicalGenerations()` |
| [How do I turn cold into warm?](#change-one-letter-at-a-time) | `ladder.shortestPath(from: "cold", to: "warm")` |
| [Can everyone find a partner?](#pair-up-the-whole-group) | `friends.maximumMatching(using: .blossom())` |
| [Which roads are bridges?](#connectivity-and-dependencies) | `roads.undirected().articulationPoints().bridges` |
| [Can I draw K₃,₃ without crossings?](#graph-families-and-bipartite-matching) | `CompleteGraph(m: 3, n: 3).isPlanar()` |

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

Put this timetable above the three calls, or run the complete example with `swift run TrainCosts`. `EdgeProtocol` needs a source and a destination. The other fields are yours.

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
    print(fastest.edges.reduce(0) { $0 + $1.minutes })  // 25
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

## Navigate a maze

Turn an array of strings into a walkable grid. A closure excludes the walls. A* uses the built-in Manhattan distance to estimate how many steps remain when you can move up, down, left or right.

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

[Run the full network](Snippets/CityNetwork.swift) with `swift run --traits Full CityNetwork`. The following blocks share the same `roads` graph. City names are the vertex IDs. Each one-way road stores its length in miles.

```swift
import Graphs

typealias Network = KeyedGraph<String, Void, UInt>
var roads = Network()
for city in ["SF", "LA", "San Diego", "Vegas", "Phoenix", "Denver"] {
    roads[city] = ()
}
roads.addEdge(from: "SF", to: "LA", value: 380)
roads.addEdge(from: "SF", to: "Vegas", value: 570)
roads.addEdge(from: "LA", to: "San Diego", value: 120)
roads.addEdge(from: "LA", to: "Vegas", value: 270)
roads.addEdge(from: "San Diego", to: "Phoenix", value: 355)
roads.addEdge(from: "Vegas", to: "Phoenix", value: 300)
roads.addEdge(from: "Phoenix", to: "Denver", value: 600)

let miles = CostDefinition<Network, UInt>.value(\.self)
```

### Traversal and views

Use `traverse` for the whole result or `search` to consume visits as you go. A view lets you change direction, close a city, or limit the length of each leg without editing the original graph.

```swift
// Traversal and lazy search
let breadth = roads.traverse(from: "SF", using: .bfs())
let depth = roads.traverse(from: "SF", using: .dfs(order: .postorder))
let bestFirst = roads.traverse(from: "SF", using: .bestFirst(heuristic: .uniform(0)))
let nearby = roads.traverse(from: "SF", using: .depthLimitedDFS(maxDepth: 2))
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
let distance = roads.shortestDistance(from: "SF", to: "Denver", using: .dijkstra(weight: miles))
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

For several trips from San Francisco, save the search result and reconstruct each path. For repeated queries between different cities, build a contraction hierarchy once.

```swift
// Reuse a search or preprocess the network
let fromSF = roads.shortestPaths(from: "SF", using: .dijkstra(weight: miles))
let distances = roads.shortestDistances(from: "SF", using: .dijkstra(weight: miles))
if let trip = fromSF.path(to: "Phoenix", in: roads) {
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

### Connectivity and dependencies

The cities form one connected region, but the one-way roads allow no round trips. Treat the roads as two-way links to find the one bridge that keeps Denver connected.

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
let tree = roads.minimumSpanningTree(using: .kruskal(weight: miles))
let prim = roads.minimumSpanningTree(using: .prim(weight: miles))
let boruvka = roads.minimumSpanningTree(using: .boruvka(weight: miles))
let cut = roads.minimumCut(using: .stoerWagner(weight: .unit))
print(tree.edgeCount, tree.totalWeight)  // 5 1670
if let cut { print(cut.cutWeight) }  // 1
```

Now give each road capacity for ten trucks per day. All traffic into Denver shares one final leg. The maximum flow is ten trucks, and the cheapest way to send four trucks uses 5,820 truck-miles.

```swift
// Flow and shipping costs
let capacity = CostDefinition<Network, Int>.uniform(10)
let trucks = roads.maximumFlow(from: "SF", to: "Denver", using: .dinic(capacityCost: capacity))
let edmondsKarp = roads.maximumFlow(
    from: "SF",
    to: "Denver",
    using: .edmondsKarp(capacityCost: capacity)
)
let fordFulkerson = roads.maximumFlow(
    from: "SF",
    to: "Denver",
    using: .fordFulkerson(capacityCost: capacity)
)
print(trucks.flowValue, trucks.minCutEdges.count)  // 10 1

let shipment = roads.minimumCostFlow(
    from: "SF",
    to: "Denver",
    capacity: capacity,
    unitCost: .value { Int($0) },
    demand: 4
)
print(shipment.flowValue, shipment.totalCost)  // 4 5820
```

### Coloring, cliques and centrality

Assign different colors to neighboring cities, find groups where every pair has a direct link, or rank cities by how often they lie on shortest paths.

```swift
// Coloring, cliques and communities
let colors = roads.colorGraph(using: .dsatur())
let greedy = roads.colorGraph(using: .greedy())
let welshPowell = roads.colorGraph(using: .welshPowell())
let groups = twoWay.findCliques(using: .bronKerbosch())
let communities = twoWay.detectCommunities(using: .louvain())
print(colors.colorCount, colors.isProper)  // 3 true
print(groups.maximalCliqueSize)  // 3

// Centrality
let degree = roads.centrality(using: .degree())
let rank = roads.centrality(using: .pageRank(dampingFactor: 0.85))
let through = roads.centrality(using: .betweenness())
let closeness = roads.centrality(using: .closeness())
let influence = twoWay.centrality(using: .eigenvector())
if let hub = through.mostCentralVertex() { print(hub) }  // Phoenix
```

## Graph models and products

[Run the graph models](Snippets/GraphModels.swift) with `swift run --traits Full GraphModels`. Start with a familiar graph, combine it with another one, then use the same search APIs on the result.

[Families and matching](#graph-families-and-bipartite-matching) · [Products](#graph-products) · [Tours](#eulerian-and-hamiltonian-tours) · [Isomorphism](#isomorphism-and-random-graphs) · [Custom properties and JSON](#custom-properties-and-serialization)

### Graph families and bipartite matching

Can you connect each of three houses to all three utilities without crossing any lines? `CompleteGraph(m: 3, n: 3)` gives you K₃,₃. For algorithms that need to know the two partitions, use `CompleteBipartiteGraph`.

```swift
import Graphs

// Graph families
let complete = CompleteGraph(count: 5)
let utilities = CompleteGraph(m: 3, n: 3)
let line = PathGraph(n: 3)
let ring = CycleGraph(n: 6)
let star = StarGraph(n: 4)
let wheel = WheelGraph(n: 5)
let ladder = LadderGraph(n: 4)
let cube = HypercubeGraph(dimension: 3)
let petersen = PetersenGraph()
print(utilities.vertexCount, utilities.edgeCount, utilities.isPlanar())  // 6 9 false

// Matching across two partitions
let shifts = CompleteBipartiteGraph(m: 3, n: 4)
let staffed = shifts.maximumMatching(using: .hopcroftKarp())
print(staffed.matchingSize)  // 3
```

[Try just the planarity test](Snippets/UtilityGraph.swift) with `swift run --traits GraphFamilies UtilityGraph`.

### Graph products

Combine two three-vertex paths. The Cartesian product allows a step in one coordinate at a time. The tensor product moves in both. The strong product allows either move, so a diagonal shortcut halves the trip.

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

An Eulerian tour uses every edge once. A Hamiltonian tour visits every vertex once before returning to the start. A directed ring has both.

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
let scaleFree = AdjacencyList.randomGraph(vertexCount: 50, using: .barabasiAlbert(averageDegree: 3))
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

## Puzzles, build tools and matching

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

if let batches = build.topologicalGenerations() {
    for batch in batches { print(batch.joined(separator: " + ")) }
} else if let cycle = build.findCycle() {
    print("Dependency cycle", cycle.vertices.joined(separator: " → "))
}
```

```text
Core
UI + Network
App
```

Try adding `("App", "Core")` to see the cycle. If your edges point from a module to its imports, reverse the graph to see who depends on Core. Here’s the [complete rebuild example](Snippets/ModuleDependencies.swift).

```swift
import Graphs

struct Module { var version: Int }
var modules = KeyedGraph<String, Module, Void>()
modules["App"] = Module(version: 1)
modules["Core"] = Module(version: 4)
modules.addEdge(from: "App", to: "Core", value: ())
modules["Core"]?.version = 5
let affected = modules.reversed().reachableVertices(from: "Core")
print(affected.sorted())  // ["App", "Core"]
```

[`swift run BuildOrder`](Snippets/BuildOrder.swift)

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

For two distinct groups, such as people and shifts, try the [ShiftPlanner app](Examples/README.md#assign-shifts-at-the-lowest-total-cost). It fills as many shifts as possible, then minimizes the total preference cost.

## Choose a graph

| I have… | Start with |
| --- | --- |
| Edges or pairs of values | `InlineGraph` |
| Stable IDs with editable records | `KeyedGraph` |
| A mutable graph that should allocate IDs | `AdjacencyList` |
| A function that returns neighbors | `LazyIncidenceGraph` |
| A board or map | `GridGraph` (GridGraph trait) |
| A dense graph with one edge per ordered pair | `AdjacencyMatrix` |
| Two known groups to match | `BipartiteAdjacencyList` (BipartiteGraph trait) |

Compare [identity, mutation and storage](Sources/Graphs/Graphs.docc/Concepts/ChoosingGraphType.md) and check [which algorithms work with each representation](Sources/Graphs/Graphs.docc/Concepts/GraphConcepts.md#when-to-use-which-protocol).

A connection is directed. `isConnected()` asks whether the network holds together when direction is ignored. A route follows the arrows. For two-way travel over a single stored link, use `undirected()` on a graph with incoming access, such as `KeyedGraph`. See [the one-way street example](Snippets/OneWayStreet.swift).


## Installation

In Xcode, add `https://github.com/tevelee/swift-graphs.git` as a package dependency and select the **Graphs** product. With Swift Package Manager, add these entries to your package and target dependencies.

```swift
// Package dependencies
.package(url: "https://github.com/tevelee/swift-graphs.git", exact: "0.8.0")
// Target dependencies
.product(name: "Graphs", package: "swift-graphs")
```

[Follow the getting started guide](Sources/Graphs/Graphs.docc/GettingStarted.md) for a complete package manifest.

## Using optional features

Run the examples from the root of this checkout. For a local dependency, use a Swift 6.2 or newer manifest to choose traits. This adds grids to the default `Pathfinding` and `Connectivity` traits.

```swift
.package(name: "swift-graphs", path: "../swift-graphs", traits: [.defaults, "GridGraph"])
```

An explicit list replaces the defaults. Include `.defaults` to keep them, or select `["Full"]` for all features. Older Swift toolchains include everything. See the [trait list](Sources/Graphs/Graphs.docc/Concepts/Architecture.md#available-traits).

## Algorithms by trait

| Trait | What it adds |
| --- | --- |
| Core (always included) | BFS, DFS, unweighted routes, orbit, structural tests, planarity, views and cancellation |
| Pathfinding (default) | Dijkstra, A*, Bellman–Ford, Dial, SPFA, Johnson, Floyd–Warshall, Yen and contraction hierarchies |
| Connectivity (default) | Components, articulation points, bridges, build order, critical path and transitive reduction |
| Optimization | Spanning forests, flow, cuts, general and bipartite matching, assignment |
| Analysis | Coloring, vertex ordering, communities and centrality |
| Advanced | Isomorphism, cliques, Eulerian and Hamiltonian routes |
| Generation | Random graph models |
| Serialization | DOT, GraphML and JSON readers and writers |

## Going further

- [Browse runnable recipes](Sources/Graphs/Graphs.docc/Recipes.md) or open the [example apps](Examples/README.md) in Xcode.
- [Choose a graph representation](Sources/Graphs/Graphs.docc/Concepts/ChoosingGraphType.md) and [compare storage backends](Sources/Graphs/Graphs.docc/Concepts/ChoosingStorageBackend.md).
- [Read and store edge costs](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md) or [observe an algorithm](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md).
- [Implement an algorithm](Sources/Graphs/Graphs.docc/Concepts/AddingAnAlgorithm.md) using the same strategy syntax as built-in operations.
- [Contribute to Swift Graphs](CONTRIBUTING.md) and look up terminology in the [glossary](GLOSSARY.md).

## License

MIT License - see [LICENSE](LICENSE.txt) file for details.

## Acknowledgments

- Inspired by the [Boost Graph Library](https://www.boost.org/doc/libs/1_82_0/libs/graph/doc/)
- Built with [Swift Collections](https://github.com/apple/swift-collections) and [Swift Algorithms](https://github.com/apple/swift-algorithms)

---

**Made with ❤️ for the Swift community**
