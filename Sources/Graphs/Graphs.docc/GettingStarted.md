# Getting Started

Find a route between two stations, then decide whether you want fewer stops or a faster trip.

## Install the package

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/tevelee/swift-graphs.git`, select **Up to Next Minor Version** and add the **Graphs** product to your target. Before 1.0, a new minor version can change or remove API. This rule accepts patch releases only.

From 1.0, the source compatibility guarantee covers both `Graphs` and the optional `GraphsSwiftUI` product. See <doc:Stability> before changing your version rule if you use `Routing`, `Tours`, `Cliques`, `Isomorphism` or `Generation`.

For a command-line app, run `swift package init --type executable --name Trip` in an empty directory. Replace `Package.swift` with this manifest.

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Trip",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.14.0"))
    ],
    targets: [
        .executableTarget(name: "Trip", dependencies: [.product(name: "Graphs", package: "swift-graphs")])
    ]
)
```

## Count rides

Replace the generated entry point with a file named `main.swift` in the same source directory. Paste this program into it and run `swift run Trip`.

@Snippet(path: "Graphs/Snippets/QuickStart")

The result is `2`. A station name is a vertex. Each pair is a directed edge from its first station to its second. The first pair also adds both stations to the graph. The reverse trip returns `nil` because the timetable has no return service. A trip from London to itself takes zero rides.

## Try a local checkout

The route examples work with the released package. To try local changes, put your Trip folder next to the repository folder named `swift-graphs`. Replace the package dependency with `.package(path: "../swift-graphs")`. Keep the target dependency on `Graphs`.

With Swift 6.2 or newer, traversal and unweighted routes are always available. Default traits add `Pathfinding`, `Connectivity`, `Planarity` and `DerivedGraphs`. To add a grid, set the manifest's tools version to 6.2 and use `.package(name: "swift-graphs", path: "../swift-graphs", traits: [.defaults, "GridGraph"])`. Earlier Swift toolchains include all features. See <doc:Architecture> for the full trait list.

## Choose a route

The airport express takes 45 minutes. A local train with one change takes 25. Replace the previous program with this one and run it again.

@Snippet(path: "Graphs/Snippets/FastestTrip")

The first route goes straight to the airport. The faster route prints `Center → Junction → Airport` and `25`. The `WeightedGraph` uses station names as keys and a `UInt` travel time on every edge. Each edge in the returned path identifies the exact service taken, even when two services have the same endpoints.

- **Fewest rides** uses breadth-first search. Passing `using: .bfs()` makes the choice explicit.
- **Least time** uses Dijkstra from the Pathfinding trait. `.value { $0 }` uses each train’s travel time as its cost. The search stops when Dijkstra visits the airport. That visit gives you both the route and its total time.
- **Only the distance** uses `shortestDistance(from:to:using:)` with `.bfs()` for steps or `shortestDistance(from:to:weight:)` for the minimum cost.

If several stops would work, pass a predicate instead of a destination.
Breadth-first search counts rides to the nearest matching stop. From Center,
the airport is two rides away. Starting at either Center or Harbor brings
the minimum down to one ride, from Harbor to Terminal.

```swift
import Graphs

let line = InlineGraph(edges: [("Center", "Junction"), ("Junction", "Airport"), ("Harbor", "Terminal")])
let terminals: Set<String> = ["Airport", "Terminal"]
let rides = line.shortestDistance(from: "Center", until: terminals.contains, using: .bfs())
let best = line.shortestDistance(fromAnyOf: ["Center", "Harbor"], until: terminals.contains, using: .bfs())
precondition(rides == 2 && best == 1)
```

## Choose the result you need

| You want | Start with |
| --- | --- |
| A yes or no answer about reachability | `graph.hasPath(from: start, to: goal)` |
| All reachable vertices | `graph.reachableVertices(from: start)` |
| Vertices and edges in traversal order | `graph.traverse(from: start)` |
| Visits you can stop consuming early | `graph.search(from: start)` |
| One route | `graph.shortestPath(from: start, to: goal)` |
| A distance to each reachable vertex | `graph.shortestDistances(from: start, using: .bfs())` |

Traversal and lazy search default to DFS. The unweighted route and distance examples use BFS. Pass `using:` when you want to configure an algorithm. The operation narrows the choices, so `.bfs()` produces visits for `search` and a traversal result for `traverse`.

If completion after `using: .` offers no strategies, check the operation’s Quick Help.
For example, `connectedComponents(using:)` accepts a custom strategy even with
all optional traits disabled. Enable `Connectivity` to use
`graph.connectedComponents(using: .dfs())` on a graph that lists its vertices.

To see what a graph holds, print it. A graph lists each vertex with its destinations, and a path lists its stops:

```text
Center → Airport (45), Junction (10)
Junction → Airport (15)
Airport
```

## Where to go next

- <doc:ReusingResults> shows how to answer the next passenger without starting over.
- <doc:Recipes> covers routes, build order, matching and planarity.
- <doc:ChoosingGraphType> helps you reuse identifiers, store properties or generate neighbors as needed.
- <doc:GraphConcepts> explains incoming edges, undirected views and connectivity.
- <doc:AlgorithmsCatalog> compares strategies by problem.
- <doc:PropertiesAndPropertyMaps> covers costs stored separately from your data.
- <doc:ObservingAlgorithms> shows how to follow a search step by step.
