# Swift Graphs

[![CI](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml/badge.svg)](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/tevelee/swift-graphs/branch/main/graph/badge.svg)](https://codecov.io/gh/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=swift-versions)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=platforms)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE.txt)

Find the fastest train, schedule a parallel build, or solve a maze in Swift. Start with pairs of values, use your own types, or generate neighbors on demand. The same `shortestPath` call works on a timetable, a grid and a set of game rules.

[Quick start](#quick-start) · [API showcase](#api-showcase) · [Choose a graph](#choose-a-graph) · [Algorithm catalog](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md) · [API reference](https://swiftpackageindex.com/tevelee/swift-graphs/documentation/graphs)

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

## API showcase

[Compare routes](#save-20-minutes-with-one-transfer) · [Solve a word ladder](#change-one-letter-at-a-time) · [Schedule builds](#build-independent-modules-in-parallel) · [Navigate a maze](#find-a-way-around-walls) · [Match friends](#pair-up-the-whole-group)

These examples use the **current checkout**, including APIs added after 0.8.0. Run the commands from the repository root. For a local package dependency, use `.package(path: "../swift-graphs")` and the same `Graphs` product. The first three examples work with [default traits](#using-optional-features).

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

## Features

### Generate a graph on demand

Can you connect each of three houses to all three utilities without crossing any lines? The `GraphFamilies` trait gives you the complete bipartite graph K₃,₃ in one line.

```swift
import Graphs

let utilities = CompleteGraph(m: 3, n: 3)
print(utilities.vertexCount, utilities.edgeCount)  // 6 9
print(utilities.isPlanar())  // false
```

[`swift run --traits GraphFamilies UtilityGraph`](Snippets/UtilityGraph.swift)

The same trait includes `PathGraph`, `CycleGraph`, `StarGraph`, `WheelGraph`, `LadderGraph`, `HypercubeGraph`, `CompleteBipartiteGraph` and `PetersenGraph`.

### Algorithms by trait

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
