# Swift Graphs

[![CI](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml/badge.svg)](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/tevelee/swift-graphs/branch/main/graph/badge.svg)](https://codecov.io/gh/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=swift-versions)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=platforms)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE.txt)

Find the fastest train, schedule a parallel build, or solve a maze in Swift. Start with pairs of values, use your own types, or generate neighbors on demand. The same `shortestPath` call works on a timetable, a grid and a set of game rules.

[Quick start](#quick-start) · [API showcase](#api-showcase) · [Graph models](#graph-models-and-products) · [Choose a graph](#choose-a-graph) · [Algorithm catalog](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md) · [API reference](https://swiftpackageindex.com/tevelee/swift-graphs/documentation/graphs)

## Quick start

How many train rides does it take to get from London to Rome? Each pair is a one-way connection.

```swift
import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.unweightedDistance(from: "London", to: "Rome") {
    print(rides)  // 2
}
```

In Xcode, add `https://github.com/tevelee/swift-graphs.git` as a package dependency and select the **Graphs** product. With Swift Package Manager, add these entries to your package and target dependencies.

```swift
// Package dependencies
.package(url: "https://github.com/tevelee/swift-graphs.git", exact: "0.8.0")
// Target dependencies
.product(name: "Graphs", package: "swift-graphs")
```

This example works with **0.8.0**. [Follow the installation guide](Sources/Graphs/Graphs.docc/GettingStarted.md) or run [`swift run QuickStart`](Snippets/QuickStart.swift) from the repository root.

## Routes and pathfinding

The rest of the README uses the **current checkout**, including APIs added after 0.8.0. Run the linked snippets from the repository root. To use the checkout in another package, see [optional features](#using-optional-features).

### Save 20 minutes with one transfer

The direct train takes **45 minutes**. Going via Junction takes **25**. One key path changes the question from “How few rides?” to “How fast?”

```swift
import Graphs

struct Train: EdgeProtocol {
    let source, destination: String
    let minutes: UInt
}

let trips = InlineGraph(edges: [
    Train(source: "Center", destination: "Airport", minutes: 45),
    Train(source: "Center", destination: "Junction", minutes: 10),
    Train(source: "Junction", destination: "Airport", minutes: 15),
])

let fewest = trips.shortestPath(from: "Center", to: "Airport")
let fastest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.minutes))
if let fewest, let fastest {
    print(fewest.vertices)  // ["Center", "Airport"]
    print(fastest.vertices)  // ["Center", "Junction", "Airport"]
}
```

The first call uses breadth-first search. The second uses Dijkstra. A `UInt` travel time guarantees a nonnegative cost. See [choosing a cost](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md#choose-a-cost-by-where-the-data-lives) for signed values and property maps.

<details>
<summary><strong>What if Junction closes for the weekend?</strong></summary>

Filter out the station for this query and watch which stops Dijkstra examines. The original timetable stays intact.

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

The observer prints `Center` and `Airport`. Use [algorithm events](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md) to trace a search or collect metrics.

</details>

[`swift run TrainCosts`](Snippets/TrainCosts.swift)

### Find a way around walls

Walk from `S` to `E` in four directions. The corners are nine steps apart on an empty board. Here, the walls force a detour. `GridGraph.cells` skips the walls and A* uses Manhattan distance to estimate the remaining steps.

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

[`swift run --traits GridGraph,Pathfinding GridRoute`](Snippets/GridRoute.swift)

The [TrailMap app](Examples/Sources/TrailMap/TrailMap.swift) draws the route. Run `swift run --package-path Examples TrailMap` or pass your own map as one argument per row.

```text
S**#..
##*#..
***#..
*###.#
*****E
13 steps
```

## API showcase

Six cities, seven one-way roads, and three ways to get from San Francisco to Denver. Use the same network to plan a trip, find a bottleneck, or estimate shipping costs.

[Traversal](#traversal-and-views) · [Shortest paths](#shortest-paths-and-alternatives) · [Connectivity](#connectivity-and-dependencies) · [Spanning trees and flow](#spanning-trees-cuts-and-flow) · [Network analysis](#coloring-cliques-and-centrality)

Run [`swift run --traits Full CityNetwork`](Snippets/CityNetwork.swift) for the complete example. The following blocks share the same `roads` graph. City names are the vertex IDs. Each edge stores its length in miles as a `UInt`.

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

### Shortest paths and alternatives

The route with the fewest stops goes through Vegas. The shortest route adds a stop and saves 15 miles. Yen’s algorithm returns all three options in order.

```swift
// One destination
let fewestStops = roads.shortestPath(from: "SF", to: "Denver")
let shortest = roads.shortestPath(from: "SF", to: "Denver", weight: miles)
let distance = roads.shortestDistance(from: "SF", to: "Denver", using: .dijkstra(weight: miles))
let bidirectional = roads.shortestPath(from: "SF", to: "Denver", using: .bidirectionalDijkstra(weight: miles))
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
let edmondsKarp = roads.maximumFlow(from: "SF", to: "Denver", using: .edmondsKarp(capacityCost: capacity))
let fordFulkerson = roads.maximumFlow(from: "SF", to: "Denver", using: .fordFulkerson(capacityCost: capacity))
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

Run [`swift run --traits Full GraphModels`](Snippets/GraphModels.swift) for the second program. It generates graphs, combines them, and saves an adjacency list with custom properties.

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

## More examples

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

Try adding `("App", "Core")` to see the cycle. If you already store module imports in the opposite direction, [reverse the graph to find what needs rebuilding](Snippets/ModuleDependencies.swift).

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

## Using optional features

On Swift 6.2 and later the defaults include `Pathfinding` and `Connectivity` alongside the core graph types and traversal APIs. A caller with a Swift 6.2 package manifest can opt in to more.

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
