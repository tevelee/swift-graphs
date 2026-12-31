# Architecture

Follow a graph operation from a call site to its strategy, storage and result.

## Overview

The direct train to the airport makes one trip in 45 minutes. Changing at
Junction takes 25 minutes. The same outgoing edges answer both questions.

@Snippet(path: "Graphs/Snippets/FastestTrip")

The first call chooses breadth-first search to minimize the number of edges.
The second chooses Dijkstra and reads travel times from stored edge values.
It consumes visits until the airport settles. The graph supplies incidences
for both strategies.

## Where to extend the library

| If you want to change… | Start with… | Example |
| --- | --- | --- |
| How to read your data | A capability in `GraphDefinitions` | Implement ``IncidenceGraph`` to generate legal moves |
| Which graph every strategy sees | A view in `GraphImplementations/Views` | Filter closed roads once before planning several routes |
| How the adjacency list stores data | A store in `GraphImplementations/Storage` | Cache incoming and outgoing rows with ``IndexedEdgeStorage`` |
| Which values a query reads or writes | A ``CostDefinition`` or ``PropertyMap`` | Read fares from a table or write distances into an array |
| Which answer an operation returns | An operation in `AlgorithmDefinitions` | Ask for a single distance, a path or a search tree |
| How to compute the answer | A strategy in `AlgorithmImplementations` | Choose Tarjan for a graph without incoming edges |
| What to record during execution | An ``AlgorithmObservation`` | Record examined vertices or successful edge relaxations |

For a custom representation, start with <doc:ProtocolOrientedDesign>.
For a strategy that works with existing representations, see
<doc:AddingAnAlgorithm>. A derived query such as condensation can reuse a
strongly connected components strategy directly.

## Algorithm definitions and implementations

The operation determines the strategy protocol. The graph and strategy agree
on one concrete graph type, including its views. A strategy receives the
graph at the call site. A configured strategy can run on another value of
that type. A running search or saved result belongs to a particular input.

| Question | Strategy protocol | Built-in examples |
| --- | --- | --- |
| Which vertices and edges did the traversal visit? | ``TraversalAlgorithm`` | Breadth-first, depth-first and best-first traversal |
| Which visit comes next? | ``SearchAlgorithm`` | BFS, DFS, Dijkstra and A* |
| Which route reaches the goal? | ``ShortestPathAlgorithm`` | BFS, Dijkstra, A* and Bellman–Ford |
| How far is a matching goal? | ``ShortestDistanceAlgorithm`` | BFS, Dijkstra and A* |
| How far is each reachable vertex? | ``ShortestDistancesAlgorithm`` | BFS, Dijkstra, Dial and the topological distance pass |
| Which routes can I reconstruct later? | ``SingleSourceShortestPathAlgorithm`` | BFS, Dijkstra, Bellman–Ford and SPFA |
| Which starting point wins each destination? | ``MultiSourceSearchAlgorithm`` | BFS, Dijkstra, uniform-cost search, Dial and 0–1 BFS |
| Which tasks can reach one another? | ``StronglyConnectedComponentsAlgorithm`` | Tarjan and Kosaraju |
| Which pairs can I choose without sharing a vertex? | ``MatchingAlgorithm`` or ``GeneralMatchingAlgorithm`` | Hopcroft–Karp on a bipartition or Edmonds' blossom on a general graph |

The spelling `.dijkstra(weight:)` selects a ``Dijkstra`` strategy.
Its lazy search produces an observed ``DijkstraVisits`` sequence. A point query
needs outgoing incidences and hashable vertices. Saving a full source row
additionally requires a vertex list. The edge cost type supplies the
accumulated distance type through ``NonnegativeWeight``. A
``ShortestPathAlgorithm`` can also return a path without exposing a cost.

### Refining a family

Some capabilities imply another operation. A
``ShortestPathUntilAlgorithm`` can use equality with a destination as its
goal predicate when vertices are equatable. A
``MinimumSpanningForestAlgorithm`` can return a spanning tree when its
forest has exactly one component. Kruskal, Prim and Borůvka all support
the forest query. Calling `startingAt(_:)` on Prim restricts it to the
chosen component, so that strategy only answers a tree query.

Other capabilities are independent. A lazy search may yield tentative
distances. Only a ``SettledSearch`` promises final distances with predecessors
settled before their children. A multi-source strategy uses one frontier
to decide the winning origin. See <doc:ProducingTrees> for the distinction
between a discovered vertex and a settled one.

### Wrapping a strategy

Use `observing` to attach handlers in order. ``ObservedAlgorithm`` conditionally
conforms to the operation protocols of its base. Configure strategy-specific
options first. Each iterator starts a fresh search. Use `settledPaths()` when
several lookups should resume the same search.

@Snippet(path: "Graphs/Snippets/NearestStations")

See <doc:AlgorithmInterfaces> for adapters such as `distancesOnly()` and
`allPairs()`, <doc:ObservingAlgorithms> for event timing, and
<doc:ReusingResults> for completion and invalidation rules.

## Storage and properties

``AdjacencyList`` selects ordered vertex storage, cached ordered edge storage
and dictionary-backed property maps. Use ``StorageBackedAdjacencyList`` to
choose a different store. A store can provide different sequence types for
all edges, incoming edges and outgoing edges. See <doc:ChoosingStorageBackend>
for the tradeoffs between ordered, CSR, COO and binary storage.

Use a graph property when a value belongs to the graph, a computed property
when it can be derived at read time, or a caller-owned map for working data.
A graph view can change the edge descriptor. Use `costFromBase(_:)` on views
that adapt a cost defined on their base graph. See
<doc:PropertiesAndPropertyMaps>.

## Modular Builds with SPM Traits

Traversal, unweighted routes and the standard list, matrix, inline, keyed and lazy representations are part of the core. Trait names are case-sensitive. To try the examples in this checkout, run `swift run QuickStart`, `swift run --traits GraphFamilies,Planarity UtilityGraph` or `swift run --traits Optimization MatchFriends`.

Starting with Swift 6.2, Swift Graphs supports **SPM traits** for modular compilation. Traits let you include only the algorithm families and graph types your project needs, reducing compile time and binary size.

### Available Traits

| Trait | Contents | Default |
|-------|----------|---------|
| **Pathfinding** | Dijkstra, A\*, Bellman-Ford, SPFA, Floyd-Warshall, Johnson, Yen, routes through several stops | Yes |
| **Connectivity** | Connected Components, SCCs, Articulation Points, Topological Sort | Yes |
| **Planarity** | Planarity test, planar embedding, straight-line drawing | Yes |
| **DerivedGraphs** | Cartesian, tensor, strong and lexicographic products, complements, state expansion | Yes |
| **Routing** | Timetables, Pareto paths, anytime and incremental planning, landmarks and agent schedules | No |
| **Optimization** | Max Flow, Min Cut, MST, Matching | No |
| **Analysis** | Coloring, Centrality, Community Detection | No |
| **Tours** | Eulerian and Hamiltonian paths and cycles, Dirac and Ore conditions | No |
| **Cliques** | Maximal clique enumeration and collection with Bron–Kerbosch | No |
| **Isomorphism** | Graph comparison and vertex mappings with VF2 and Weisfeiler–Lehman | No |
| **Generation** | Random graph generators | No |
| **Serialization** | DOT, GraphML, JSON | No |
| **GridGraph** | 2D grid-based graphs | No |
| **BipartiteGraph** | Mutable bipartite adjacency list | No |
| **SpecializedStorage** | CSR, COO, Binary storage backends | No |
| **GraphFamilies** | Complete, complete bipartite, cycle, path, star, wheel, ladder, hypercube and Petersen graphs | No |
| **Full** | All of the above | No |

### Usage

```swift
// In your Package.swift, with swift-tools-version 6.2 or later
dependencies: [
    .package(
        url: "https://github.com/tevelee/swift-graphs.git",
        .upToNextMinor(from: "0.14.0"),
        traits: [.defaults, "GridGraph", "Optimization"]
    )
]
```

A list of traits replaces the default ones, so include `.defaults` to keep Pathfinding, Connectivity, Planarity and DerivedGraphs. Use `["Full"]` for everything. Routing enables Pathfinding automatically. For example, `traits: [.defaults, "Routing"]` adds planning to the default traits, while `traits: ["Routing"]` includes planning and pathfinding alone.

SwiftPM combines trait requests for the same package across the dependency graph.
For example, a trip planner can request `traits: []` and a reporting package can
request `["Full"]`. In an app that uses both, the planner also sees the Full
API when it imports `Graphs`. To keep suggestions focused inside a helper,
choose the graph capabilities it needs. See <doc:GraphConcepts#Focus-code-completion-in-a-helper>.

When you call something from a trait that is not enabled, the compiler names the trait:

```
error: 'dinic(capacity:)' is unavailable: Enable the "Optimization" trait of swift-graphs in Package.swift.
```

The messages come from stand-ins in `Sources/Graphs/DisabledTraits`. A new strategy or entry point needs one there, and a call in `TraitMessagesTests`.

### Why does `using:` sometimes have no suggestions?

Core accepts a custom strategy for the operations below. If you type a dot after `using:`, the editor can only suggest built-in strategies when you enable the corresponding trait and the graph meets the strategy’s requirements.

| Call in Core | Enable | Example strategies |
| --- | --- | --- |
| `graph.allPaths(from: a, to: b, using: mine)` | Pathfinding | `.dfs()`, `.yen(weight: cost)` |
| `graph.kShortestPaths(from: a, to: b, k: 3, using: mine)` | Pathfinding | `.yen(weight: cost)` |
| `graph.topologicalSort(using: mine)` | Connectivity | `.dfs()`, `.kahn()` |
| `graph.stronglyConnectedComponents(using: mine)` | Connectivity | `.tarjan()`, `.kosaraju()` |
| `graph.isPlanar(using: mine)` | Planarity | `.leftRight()`, `.eulerFormula()` |

Graph operations for Analysis, Optimization, Tours, Cliques and Isomorphism require their trait even when the caller provides the algorithm. Eulerian eligibility checks remain in Core. You can still implement the strategy protocols and call their methods directly. See <doc:Migration> for examples. Earlier Swift manifests include all features.

## See Also

- <doc:ProtocolOrientedDesign>
- <doc:PluggableArchitecture>
- <doc:AlgorithmInterfaces>
- ``Graph``
- ``IncidenceGraph``
