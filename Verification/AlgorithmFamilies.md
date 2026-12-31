# Choosing and substituting graph algorithms

Start with the question the caller needs to answer. Specify a cost when it changes the answer.
Pick a strategy when the caller needs its constraints, work limits, observations or result.

```swift
import Graphs

let roads = WeightedGraph<Int, UInt> {
    (0, 1, 7)
    (0, 2, 1)
    (2, 1, 2)
}

let fewestEdges = roads.shortestPath(from: 0, to: 1)
let cheapest = roads.shortestPath(from: 0, to: 1, weight: .value)
let explicit = roads.shortestPath(from: 0, to: 1, using: .dijkstra(weight: .value))
let nearby = roads.shortestPath(
    from: 0, using: .dijkstra(weight: .value).withinCost(3).until { $0 == 1 }
)
```

The first query takes the direct edge. With Pathfinding enabled the other three go through
vertex 2. A generic client can accept `some ShortestPathAlgorithm<G>` for a point query.
Require `ShortestPathUntilAlgorithm` when the caller supplies a goal predicate.
The [weighted clients](../Tests/GraphsPublicInterfaceTests/WeightedFactoryTests.swift)
exercise inference with graph properties, custom storage and observations.

## Family review

The first column omits the common `Algorithm` suffix. Each row groups operations
that a client might consider interchangeable. The linked tests exercise public calls.

### Search and routes

| Protocols | Start here | What a generic client needs |
| --- | --- | --- |
| Search, Traversal | `search(from:)` streams visits. `traverse(from:)` collects vertices and edges. | Keep the [DFS orders](../Tests/GraphsPublicInterfaceTests/TraversalLimitsTests.swift) distinct. Search finishes vertices by default. Traversal discovers them in preorder. Iterative deepening supports both. |
| SearchTree, MultiSourceSearch | Use `searchTree` for ancestry and `fromAnyOf(sources).search(using:)` for competing origins. | A [search forest](../Tests/GraphsPublicInterfaceTests/SearchForestTests.swift) needs consistent parents. A vertex reached under two origins can have different continuations. |
| ShortestPath, ShortestPathUntil, ShortestDistance | Use BFS for fewest edges and Dijkstra for nonnegative costs. For distance alone use `shortestDistance`. | A [predicate](../Tests/GraphsPublicInterfaceTests/GoalDistanceTests.swift) can work without equality. Comparing a destination needs equality. A distance strategy need not reconstruct a path. |
| ShortestDistances, SingleSourceShortestPath, ShortestPathsForAllPairs | Request a distance map, a saved row with predecessors, or all pairs. | A [caller-owned map](../Tests/GraphsPublicInterfaceTests/ShortestDistancesInterfaceTests.swift) can support non-hashable vertices. Repeating rows needs an enumerable domain. Keep `.allPairs()` explicit. |
| AllShortestPaths, AllShortestPathsUntil, SingleSourceAllShortestPaths, ShortestPathSequence, ShortestPathCount | Use `allShortestPaths` for ties, `lazy.allShortestPaths` for incremental consumption, or `shortestPathCount` for a count. | [Predecessor recording](../Tests/GraphsPublicInterfaceTests/PredecessorPolicyTests.swift) changes the result. A policy that depends on arrival history cannot generally merge arrivals at a vertex. |
| AllPaths, KShortestPaths | `allPaths` defaults to DFS over simple paths. Choose Yen for ranked enumeration or a bounded prefix. | An ordinary client sequence is valid. Observing a lazy sequence needs matching events. Keep both Yen factories because [these protocols](../Sources/Graphs/AlgorithmDefinitions/AllPaths.swift) have different observation requirements. |
| StopRoute | Use `shortestRoute(from:to:visiting:)` when the order of the stops is free. It picks Held–Karp for a few stops and 2-opt for many. | A strategy receives [the stops as given](../Tests/GraphsTests/Algorithms/StopRouteTests.swift), with repetitions. It needs a distance between every two stops, so the search is a parameter. Only an exact strategy may set `isOptimal`. |
| LongestPath | Use `longestPath` with signed costs on an acyclic route region. | A [DAG distance map](../Tests/GraphsPublicInterfaceTests/DAGDistanceTests.swift) additionally needs topological order. A point query can order its own route region. |
| EarliestArrival, ParetoRoute | Ask for `earliestArrival` with a departure time or `paretoPaths` with multiple objectives. | Retain [arrival time](../Tests/GraphsPublicInterfaceTests/TimetableTests.swift) and [nondominated costs](../Tests/GraphsPublicInterfaceTests/ParetoTests.swift) alongside routes. A scalar edge cost loses this information. |
| AnytimePath, IncrementalPath | Iterate `pathSolutions` for improving bounds. Keep a `planner` for edits. | A repeated route can improve its [guarantee](../Tests/GraphsPublicInterfaceTests/AnytimeTests.swift). A planner owns [repair state](../Tests/GraphsPublicInterfaceTests/IncrementalTests.swift) across queries. |
| MultiAgentPath, Waypoint | Use `agentSchedules` for coordinated movement and `waypoints` for a geometric route. | [Waiting and visibility](../Tests/GraphsPublicInterfaceTests/RoutingCustomizationTests.swift) make consecutive positions different from a sequence of adjacent graph edges. |
| Orbit | Use `Orbit` with a successor function. First-visit tracking is the default. | [Floyd and first visit](../Tests/GraphsPublicInterfaceTests/OrbitStrategyTests.swift) expose the same tail and period. The successor determines the domain. No graph storage is required. |

### Structure and connectivity

| Protocols | Start here | What a generic client needs |
| --- | --- | --- |
| ConnectedProperty, CyclicProperty, TreeProperty, BipartiteProperty, Bipartition | Use the Boolean queries for decisions. Request `bipartition` for the two sides. | The built-in walks need vertex enumeration. A [client strategy](../Tests/GraphsPublicInterfaceTests/PropertyStrategyDispatchTests.swift) can supply its own domain. A decision alone cannot produce colors. |
| WeakComponentSequence, StrongComponentSequence | [Lazy components](../Tests/GraphsPublicInterfaceTests/LazyGraphQueryTests.swift) use DFS and Tarjan. | Accept strategies that can yield each group as it finishes. |
| ConnectedComponents, StronglyConnectedComponents, ArticulationPoints | Defaults use DFS, Kosaraju and Tarjan respectively. | Tarjan can compute strong components from outgoing rows. Kosaraju also needs incoming rows. Preserve [cut vertices and bridges](../Tests/GraphsPublicInterfaceTests/StrategyDispatchTests.swift) as distinct witnesses. |
| TopologicalSort, Dominators | Use `topologicalSort()` for an order or cycle evidence. Use `dominatorTree` for a single entry. | [Kahn](../Tests/GraphsPublicInterfaceTests/PrioritizedKahnTests.swift) supports ready-vertex priority. Multiple entries can produce a [dominator forest](../Tests/GraphsPublicInterfaceTests/DominatorTreeTests.swift). |
| EulerianPath, EulerianCycle, HamiltonianPath, HamiltonianCycle | Use Hierholzer to cover edges and backtracking to cover vertices. | Path and cycle strategies can share construction. A cycle must close. [Candidate order](../Tests/GraphsPublicInterfaceTests/CandidateOrderingTests.swift) can change the first valid tour. |
| DiracProperty, OreProperty | Use `satisfiesDirac` or `satisfiesOre` to check a sufficient condition. | A failed condition leaves the Hamiltonian question open. Keep the [two tests](../Sources/Graphs/AlgorithmDefinitions/GraphProperties/HamiltonianProperty.swift) separate from tour construction. |
| PlanarProperty, PlanarEmbedding, PlanarDrawing | Use `isPlanar` for the decision, `planarEmbedding` for cyclic orders and `planarDrawing` for positions. | The [decision](../Tests/GraphsPublicInterfaceTests/PlanarityDecisionTests.swift) defaults to left-right testing. An edge bound alone cannot provide an embedding. |
| Isomorphism | Use `isIsomorphic` for a decision or `findIsomorphism` for a mapping. | VF2 supplies an exact default. A valid [mapping](../Tests/GraphsPublicInterfaceTests/StructureCustomizationTests.swift) must preserve the requested labels and incidences. |

### Optimization, analysis and generation

| Protocols | Start here | What a generic client needs |
| --- | --- | --- |
| MinimumSpanningTree, MinimumSpanningForest, SpanningTreeEdges | The weighted conveniences use Kruskal. Choose `spanningTreeEdges` to consume selections incrementally. | [Rooted Prim](../Tests/GraphsPublicInterfaceTests/StrategyRootsTests.swift) can cover a single component. A forest must also retain isolates. |
| GeneralMatching, Matching | `maximumMatching()` selects blossom on general graphs and Hopcroft–Karp on a bipartite graph. | Preserve [partition-specific results](../Tests/GraphsPublicInterfaceTests/MatchingResultTests.swift). An explicit weighted objective can distinguish matchings of equal cardinality. |
| MaximumFlow, MinimumCostFlow, MinimumCut | The conveniences use Edmonds–Karp, successive shortest paths and Stoer–Wagner respectively. | Keep the [flow and residual witnesses](../Tests/GraphsPublicInterfaceTests/FlowVerificationTests.swift), feasibility and total cost, and global cut partitions distinct. A global cut has no prescribed terminals. |
| Centrality, PageRank, PersonalizedPageRank | `centrality()` defaults to degree. Choose PageRank for iterative scoring. | Preserve [convergence parameters](../Tests/GraphsPublicInterfaceTests/RankModifierTests.swift) across personalization. Invalid restart weights can throw. The map form also reports convergence. |
| CommunityDetection, CliqueDetection, MaximalCliqueSequence | Use Louvain for a partition and Bron–Kerbosch for maximal cliques. | Communities carry modularity. Cliques can overlap and [lazy enumeration](../Tests/GraphsPublicInterfaceTests/ConstrainedCliquesTests.swift) can stop after a prefix. |
| Coloring, VertexOrdering | Use greedy coloring or request a vertex order directly. The default order uses smallest last. | [Custom orders](../Tests/GraphsPublicInterfaceTests/OrderingCustomizationTests.swift) can be reused. A coloring reports properness and the number of colors. |
| RandomGraph | Choose a random model or pass a strategy to `randomGraph(vertexCount:using:)`. | A [generator](../Tests/GraphsPublicInterfaceTests/AlgorithmObservationFamilyInterfaceTests.swift) mutates the receiving graph and consumes random state. Keep construction and appending distinct. |

## Factory decisions

The [capability review](CapabilityReview.md) covers the underlying graph requirements.
The following decisions address lookup when a client works with multiple protocols.

- Share a constructor when it produces the same concrete strategy with the same defaults.
  The search and tour factories in [#87](https://github.com/tevelee/swift-graphs/pull/87)
  and the DAG and iterative deepening factories in [#99](https://github.com/tevelee/swift-graphs/pull/99)
  use this rule. The operation still checks the strategy’s conditional conformance.
- Keep contextual overloads that lead to different adapters. For example, a Dijkstra
  search, a traversal of examined edges and repeated all-pairs queries ask for
  different outputs. Keep overloads with distinct input domains such as integer
  and floating-point centrality distances or blocked grid cells and predicates.
- Match lookup priority in unavailable declarations. [#100](https://github.com/tevelee/swift-graphs/pull/100)
  preserves the Pathfinding hint when a generic caller needs both Yen operations.

## Verification

Run [the strategy client check](check-strategy-families) after a Swift 6.4 debug build.
For every public protocol ending in `Algorithm`, it compiles a generic client that attaches
an observer and passes the result back to the same operation. The primary associated types
and event type must match. Searches also retain their concrete search sequence, and
incremental strategies retain their planner. An observed all-paths strategy must return
`ObservedAlgorithm<A.PathSequence>` so the sequence can deliver the strategy's events.
The linked tests cover runtime behavior.

To check another compiler, generate the client on Swift 6.3 and compile it against the
same revision and traits on both toolchains. Swift 6.2.0 can abort during symbol extraction
for the event constraint on `AllPathsAlgorithm`. Reusing the client lets that compiler
check the calls and emit debug information without extracting symbols. For example,
with both toolchains installed through Swiftly, run these commands from the package root.

```bash
(
    set -e
    work=$(mktemp -d)
    trap 'rm -r "$work"' EXIT
    swiftly run swift build --target Graphs --enable-all-traits +6.3
    swiftly run bash Verification/check-strategy-families --emit-client +6.3 > "$work/Client.swift"
    swiftly run swift build --target Graphs --enable-all-traits --scratch-path "$work/build" +6.2
    swiftly run swiftc -c -g -warnings-as-errors -I "$work/build/debug/Modules" "$work/Client.swift" -o "$work/Client.o" +6.2
)
```

See [contributing](../CONTRIBUTING.md#testing) for the trait and negative client checks.

### Scope of the consolidation

The Swift 6.3.3 comparison below starts at `072227ba` and includes the three factory
changes linked above. It counts instance methods on graph protocols and static
methods on protocols inheriting from `AlgorithmObserving`, including the roots.
It excludes synthesized, deprecated and unavailable declarations and disabled
trait placeholders. A spelling includes the argument labels. The separate
`AllPathsAlgorithm` protocol falls outside the factory counts.

| Build | Strategy protocols checked | Graph methods preserved | Factory declarations before | After | Spellings preserved |
| --- | ---: | ---: | ---: | ---: | ---: |
| Core | 53 | 216 | 35 | 28 | 16 |
| Default | 53 | 251 | 104 | 69 | 39 |
| All traits | 62 | 317 | 166 | 128 | 93 |

Moving a factory changes its declaring protocol. Rebuild binary clients.
An unchanged spelling cannot guarantee source compatibility with every client
extension. Test concrete calls, paired protocols and disabled traits separately.
