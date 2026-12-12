# Swift Graphs

[![CI](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml/badge.svg)](https://github.com/tevelee/swift-graphs/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/tevelee/swift-graphs/branch/main/graph/badge.svg)](https://codecov.io/gh/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=swift-versions)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![Swift Package Index](https://img.shields.io/endpoint?url=https://swiftpackageindex.com/api/packages/tevelee/swift-graphs/badge?type=platforms)](https://swiftpackageindex.com/tevelee/swift-graphs)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE.txt)

Find routes, order dependencies and match people to jobs in Swift. Start with pairs of values or a function that computes neighbors. When your data grows, you can change storage, costs and algorithms independently.

[Getting started](Sources/Graphs/Graphs.docc/GettingStarted.md) · [Choosing a graph](Sources/Graphs/Graphs.docc/Concepts/ChoosingGraphType.md) · [Algorithm catalog](Sources/Graphs/Graphs.docc/AlgorithmsCatalog.md) · [Published API documentation](https://swiftpackageindex.com/tevelee/swift-graphs/documentation/graphs)

## Quick start

In Xcode, add `https://github.com/tevelee/swift-graphs.git` as a package dependency and select the **Graphs** product. With Swift Package Manager, add these entries to your package and target dependencies.

```swift
// Package dependencies
.package(url: "https://github.com/tevelee/swift-graphs.git", exact: "0.8.0")
// Target dependencies
.product(name: "Graphs", package: "swift-graphs")
```

How many train rides does it take to get from London to Rome? Each pair is a one-way connection.

```swift
import Graphs

let trains = InlineGraph(edges: [("London", "Paris"), ("Paris", "Rome")])
if let rides = trains.unweightedDistance(from: "London", to: "Rome") {
    print(rides)  // 2
}
```

[Run this example](Snippets/QuickStart.swift) with `swift run QuickStart` in this checkout.

## Try a problem

Run these commands from the repository root on the current checkout. The [recipe guide](Sources/Graphs/Graphs.docc/Recipes.md) explains the choices.

| Question | Command | Source |
| --- | --- | --- |
| Which train is fastest? | `swift run TrainCosts` | [Compare two routes](Snippets/TrainCosts.swift) |
| What needs rebuilding? | `swift run ModuleDependencies` | [Follow dependencies backward](Snippets/ModuleDependencies.swift) |
| What can run in parallel? | `swift run BuildOrder` | [Schedule tasks](Snippets/BuildOrder.swift) |
| How many pairs can I form? | `swift run --traits Optimization MatchFriends` | [Match friends](Snippets/MatchFriends.swift) |
| Can I draw K₃,₃ without crossings? | `swift run --traits GraphFamilies UtilityGraph` | [Test planarity](Snippets/UtilityGraph.swift) |

For a complete SwiftPM app, open [the examples package](Examples/README.md) to solve a maze or assign work shifts. Both examples accept command-line arguments and include tests.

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

## Get the route and compare costs

**Using this checkout** gives you the new path conveniences. These examples target the source in this repository. For a local SwiftPM dependency use `.package(path: "../swift-graphs")` with the same product. The remaining programs use APIs introduced after 0.8.0.

```swift
import Graphs

struct Train: EdgeProtocol {
    let source, destination: String
    let minutes: UInt
}

let trips = InlineGraph(edges: [
    Train(source: "A", destination: "C", minutes: 45),
    Train(source: "A", destination: "B", minutes: 10),
    Train(source: "B", destination: "C", minutes: 15)
])

let fewest = trips.shortestPath(from: "A", to: "C")
let fastest = trips.shortestPath(from: "A", to: "C", weight: .edge(\.minutes))
if let fewest, let fastest {
    print(fewest.vertices)   // ["A", "C"]
    print(fastest.vertices)  // ["A", "B", "C"]
}
```

[Run this example](Snippets/TrainCosts.swift) with `swift run TrainCosts` in this checkout.

With no weight, breadth-first search minimizes the number of edges. With a weight, Dijkstra minimizes total cost. Because `minutes` is a `UInt`, the compiler knows it can’t be negative. For signed data, see [choosing a cost](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md#choose-a-cost-by-where-the-data-lives).

## Using optional features

On Swift 6.2 and later the defaults include `Pathfinding` and `Connectivity` alongside the core graph types and traversal APIs. A caller with a Swift 6.2 package manifest can opt in to more.

```swift
.package(name: "swift-graphs", path: "../swift-graphs", traits: [.defaults, "GridGraph"])
```

An explicit list replaces the defaults. Include `.defaults` to keep them, or select `["Full"]` for all features. Older Swift toolchains include everything. See the [trait list](Sources/Graphs/Graphs.docc/Concepts/Architecture.md#available-traits).

### Find a route on a grid

With `GridGraph` and `Pathfinding` enabled, A* can use Manhattan distance to estimate how many steps remain. The default grid allows four directions and `.unit` makes each step cost one.

```swift
import Graphs

let grid = GridGraph(width: 10, height: 10)
let goal = GridGraph.Vertex(x: 9, y: 9)
let route = grid.shortestPath(
    from: .init(x: 0, y: 0),
    to: goal,
    using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
)
if let route {
    print(route.edges.count)  // 18
}
```

[Run this example](Snippets/GridRoute.swift) with `swift run --traits GridGraph,Pathfinding GridRoute`.

## Features

**GraphFamilies trait** (edges generated on demand)
- **CompleteGraph** - Complete graph Kₙ or complete bipartite graph Kₘ,ₙ
- **PathGraph** - Directed path P_n
- **CycleGraph** - Directed cycle C_n
- **StarGraph** - Hub + n leaves S_n
- **WheelGraph** - Hub connected to a cycle W_n
- **LadderGraph** - 2×n ladder graph
- **HypercubeGraph** - Boolean hypercube Q_n
- **CompleteBipartiteGraph** - Complete bipartite K_{m,n}
- **PetersenGraph** - The Petersen graph with both directions for every pair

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
