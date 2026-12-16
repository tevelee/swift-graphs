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

Keep separate factories for search and distance maps. For example, Dial can
write a caller-owned map without a hashable vertex descriptor. Its settled
search needs hashable vertices. A saved single-source row also needs the
vertex list to represent unreachable vertices. The same factory spelling
at these call sites serves different requirements.
