# Graph capability and strategy review

The most useful test for an extension is a client that knows only the protocols
promised by the operation. A concrete adjacency list hides excess requirements
because it already provides vertex and edge lists, incoming edges and properties.

## Scope

The December 2026 review compared public Swift 6.3 symbol graphs with the
implementation and plain `import Graphs` clients. The [architecture guide](../Sources/Graphs/Graphs.docc/Concepts/Architecture.md)
maps operations to strategies. The [protocol guide](../Sources/Graphs/Graphs.docc/Concepts/ProtocolOrientedDesign.md)
explains the guarantees a view can keep.

| Public declarations | Default traits | All traits |
| --- | ---: | ---: |
| Protocols | 110 | 125 |
| Types conforming to Graph | 33 | 44 |
| Protocols with names ending in Algorithm | 53 | 62 |
| Such protocols with a built-in implementation or adapter | 35 | 62 |
| Concrete strategy and adapter types | 56 | 106 |
| Those types serving multiple algorithm protocols | 20 | 30 |

Counts follow `conformsTo` and `inheritsFrom` in the [public symbol snapshots](../.github/api-diff/api_diff.py).
Count each nominal type once, including nested and conditionally conforming types.
Exclude `ObservedAlgorithm` and `DisabledAlgorithm` from the implementation counts.
A conditional conformance only applies when the constraints hold. For example,
the default module exposes protocols for optional families such as matching
while the concrete strategies require Optimization. The inventory measures
declarations. Behavioral coverage comes from separate tests.

## Findings and checks

| Area | Decision | Evidence |
| --- | --- | --- |
| Graph requirements | Keep vertex and edge enumeration independent. Derive counts from collections while preserving specialized implementations and explicit single-pass counts. | [Collection graph clients](../Tests/GraphsPublicInterfaceTests/CollectionGraphTests.swift) |
| View composition | Preserve the original adjacency, lookup, partitions and child positions when the transformation keeps their meaning. Test hidden parallel edges, isolated vertices and right-only children. | [Preserved topology](../Tests/GraphsPublicInterfaceTests/PreservedTopologyTests.swift) and [view capabilities](../Tests/GraphsPublicInterfaceTests/ViewCapabilitiesTests.swift) |
| Property readers | An acyclic view, indexed tree, forest or spanning result can offer both readers when its generic base supplies them independently. | [Derived graphs](../Tests/GraphsPublicInterfaceTests/DerivedPropertyGraphTests.swift) |
| Graph property strategies | Explicit connectivity, cycle, tree, bipartiteness, bipartition, Dirac and Ore queries can use the strategy's own vertex domain. Keep the vertex list on built-in strategies that enumerate it. | [Generic clients](../Tests/GraphsPublicInterfaceTests/PropertyStrategyDispatchTests.swift) and [unsupported calls](check-public-api) |
| Weighted search | One shared initialization path seeds a fresh frontier per iterator. Uniform-cost search skips weight reads into settled vertices even with multiple origins. | [Independent route enumeration](../Tests/GraphsPublicInterfaceTests/UniformCostStrategyTests.swift) covers four strategies on all 729 assignments of absent, free and unit-cost edges to a six-edge topology. |
| Mutation | Left-first insertion cannot install a right child by itself. Reject that default write before removing an existing edge. Explicit positional stores can support either slot independently. | [Default setters](../Tests/GraphsPublicInterfaceTests/DefaultBinaryMutationTests.swift) and [binary stores](../Tests/GraphsPublicInterfaceTests/BinaryStorageTests.swift) |

### Where the distinctions matter

- **Search and routing.** Preserve the distinction between visiting, discovering
  and settling. A* can reopen vertices. Contextual BFS may reach the same
  vertex under two origins with different continuations. A single parent per
  vertex cannot represent every such route. Keep [forest construction](../Sources/Graphs/AlgorithmDefinitions/Trees/SearchForest.swift)
  fallible and retain per-origin predecessors for route queries.
- **Connectivity and optimization.** Tarjan works with outgoing rows and a
  vertex list. Kosaraju also needs incoming rows. A rooted Prim query covers
  one component, while the forest operation covers isolates as well. Keep
  these constraints on the corresponding strategies and result types.
- **Analysis, advanced algorithms and generation.** The observer wrapper
  has a conformance path to every algorithm protocol in the all-traits
  snapshot. Exercise the actual wrapper with its constraints. For example,
  personalized PageRank validates input before writing scores, clique
  sequences defer work until iteration, and a random generator carries
  state across draws. A conformance alone proves none of these behaviors.

## Compatibility

Swift's API digester flags seven changed generic signatures relative to
`c2f72520` in the default and all-traits builds. The explicit graph property
operations above each dropped `VertexListGraph`. Existing calls using the
built-in factories compiled against both revisions on Swift 6.3.3. That
check covers representative source clients. Rebuild downstream binaries
and check any client extensions with overlapping names.

## Follow-up verification

1. **Binary mutation.** Both positional setters must preserve the graph
   on failure. [Default setter tests](../Tests/GraphsPublicInterfaceTests/DefaultBinaryMutationTests.swift)
   check both slots with removed and live replacement candidates. Only
   conformers that implement the positional setters can replace an edge.
   See the [migration guide](../Sources/Graphs/Graphs.docc/Migration.md#replacing-a-binary-child).
2. **Trait diagnostics.** The Swift 6.3 Linux [core job](../.github/workflows/ci.yml)
   runs the [client checks](check-public-api) with default traits disabled.
   Multi-source BFS must compile. Dijkstra, uniform-cost, Dial and 0–1 BFS
   must each report that the Pathfinding trait is required.
3. **Composed views.** [View laws](../Tests/GraphsPublicInterfaceTests/ComposedViewLawTests.swift)
   exercise 512 combinations of vertex and edge selections in three orders.
   An independent endpoint table checks identity, multiplicity, degree and
   computed sources across reversal. Declared partitions retain isolates.
   [Negative clients](check-public-api) reject rooted-tree assumptions after
   vertex filtering and reversal.
4. **Strategy factories.** [Generic clients](../Tests/GraphsPublicInterfaceTests/WeightedFactoryTests.swift)
   exercise lazy searches, observed multi-source visits, a partial distance
   map, a complete row, all pairs, nearest goals and tied routes. They use
   `.value`, explicit storage and strategy modifiers. The same bodies
   type-check against unavailable declarations in a core build. The probe
   also checks diagnostics for a work limit, custom A* priority and
   backtracking Dijkstra.

### Factory compatibility

`ShortestPathUntilAlgorithm` inherits factories from `ShortestPathAlgorithm`.
`AllShortestPathsUntilAlgorithm` does the same for `AllShortestPathsAlgorithm`.
The generic clients compiled with Swift 6.3.3 before and after removing six
duplicate factories from each refinement. Swift's API digester reports
all twelve removed declarations. Rebuild binary clients and verify any
overlapping client extensions before release.

## Strategies shared by several operations

A client can take a strategy once and use it for two questions. For example,
the following client asks for one route and its cost on the same network.

```swift
typealias Network = WeightedGraph<Int, UInt>

func route<A: ShortestPathAlgorithm<Network> & ShortestDistanceAlgorithm<Network, UInt>>(
    in graph: Network, using strategy: A
) -> ([Int]?, UInt?) {
    let path = graph.shortestPath(from: 0, to: 1, using: strategy)
    let cost = graph.shortestDistance(from: 0, to: 1, using: strategy)
    return (path?.vertices, cost)
}

let roads = Network { (0, 1, 5) }
let trip = route(in: roads, using: .dijkstra(weight: .value))
```

This example runs two queries. To reuse search progress, keep a
[settled search](../Sources/Graphs/Graphs.docc/Concepts/ReusingResults.md).
Previously the client needed an explicit `DijkstraSearch<Network, UInt>(weight: .value)`
because both protocols supplied an equally good factory. A single factory on
`SettledSearchFactories` constrains `Self` to the concrete strategy.
The [completion check](check-algorithm-completions) asks SourceKit for the
actual suggestions after `using: .` in a downstream client. The
[compiler checks](check-public-api) separately exercise generic compositions,
trait diagnostics and adapter requirements.

### Inventory and compatibility

The [API comparison](../.github/api-diff/api_diff.py) counts public instance
methods on graph protocols and static methods on strategy protocols, including
the root protocols. The counts below exclude synthesized members, disabled
trait placeholders and unconditionally unavailable or deprecated declarations.
A spelling includes the argument labels and ignores the declaring protocol.

| Swift 6.3.3 configuration | Graph methods, unchanged | Factory declarations at `072227ba` | After search and tour changes ([#87](https://github.com/tevelee/swift-graphs/pull/87)) | Distinct factory spellings, unchanged |
| --- | ---: | ---: | ---: | ---: |
| Core | 216 | 35 | 29 | 16 |
| Default | 251 | 104 | 72 | 39 |
| All traits | 317 | 166 | 131 | 93 |

Across all traits the API digester reports 47 removed declarations. The
symbol graph adds 12 shared declarations. Rebuild binary clients. The
source checks cover representative calls and cannot rule out conflicts
with downstream extensions.

### Which factories belong together?

| Caller task | Decision |
| --- | --- |
| Choose a search, a point query, a distance map or a saved row | Share the constructor. Dial can fill a caller-owned map without hashing vertices. Its settled search needs hashable vertices and a saved row also needs a vertex list. Check the [non-hashable map client](../Tests/GraphsPublicInterfaceTests/ShortestDistancesInterfaceTests.swift). |
| Find either a path or a cycle | Share Hierholzer, backtracking and heuristic constructors. The [tour clients](../Tests/GraphsPublicInterfaceTests/SharedTourFactoryTests.swift) ask both questions before and after closing a chain. |
| Keep tied predecessors, repeat rows or collect selected edges | Keep the contextual factories for `recordingAllPredecessors()`, `allPairs()` and `traversal(edges:)`. Each chain produces a different strategy type. |
| Select BFS for connectivity, tree recognition or bipartiteness | Keep the distinct strategies. A shared traversal order alone does not determine the operation. |
| Choose an order for DFS | Preserve the separate defaults. Traversal defaults to preorder. An unqualified DFS search yields visits on completion. |
| Compute centrality or restrict grid movement | Preserve overloads for integer and floating-point distances, and for blocked sets and predicates. The accepted inputs differ. |

The [client probe](check-public-api) compiles 68 calls across pairs of
search protocols. On the baseline, 19 were ambiguous and one custom A*
priority expression failed to produce a compiler diagnostic. The
[search tests](../Tests/GraphsPublicInterfaceTests/SharedSearchFactoryTests.swift)
also check the paths and costs. The probe checks that bare strategies still
fail where an adapter is required. The core build checks that a paired
Dijkstra client receives the Pathfinding diagnostic.

### DAG paths and iterative deepening

The [separate factory review](https://github.com/tevelee/swift-graphs/pull/99)
covers `dag(weight:)` and `iterativelyDeepeningDFS(maxDepth:)`. The paired
clients already compiled on the baseline. Sharing the declarations removes
three more duplicates while preserving the following distinctions.

- DAG point queries can use an incidence graph. A DAG distance map needs a
  topologically ordered graph. On a checked DAG, the same observed strategy
  can answer both shortest and longest path queries and produce a distance map.
- Iterative deepening uses the same depth limit for a lazy search and an
  eager traversal. Plain `dfs()` still yields completion order for search
  and preorder for traversal.
