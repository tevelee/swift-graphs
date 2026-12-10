# Property-based tests

`Tests/GraphsPropertyTests` checks the public algorithms against generated graphs with [PropertyBased](https://github.com/x-sheep/swift-property-based) 2.1, a Swift Testing library with shrinking. The target runs inside `swift test`, so it needs no separate package or process. It is declared only in `Package@swift-6.2.swift`, because PropertyBased requires Swift 6.2 or newer.

This branch evaluates the library. It sits beside the generated verification in [`Verification/`](../Verification/README.md), which it does not replace.

## Run locally

```sh
swift test --enable-all-traits --filter GraphsPropertyTests
PROPERTY_ITERATIONS=10000 swift test --enable-all-traits --filter GraphsPropertyTests
```

Without `--enable-all-traits` the trait-gated suites compile out and only the remaining suites run. `PROPERTY_ITERATIONS` sets the number of inputs for each property. The default is 100.

A failure prints the shrunk input and a seed:

```text
Failure occured with input GraphSpec(1 vertices; 0→0:0).
   (shrunk down from GraphSpec(1 vertices; 0→0:3 0→0:8 0→0:8 0→0:0 0→0:2 0→0:5) after 7 iterations)
Add `.fixedSeed("Wfn66bMYzI3NZug4Ki8iBPP1mzWvWRkgO4K7aNV9I6k=")` to the Test to reproduce this issue.
```

## Inputs

`GraphGen.graph` produces directed multigraphs with up to seven vertices, 14 edges and weights from 0 through 9. Loops and parallel edges are on unless a property turns them off. Up to two isolated vertices are added after the highest endpoint, so shrinking an edge also shrinks the vertex count.

A uniform span from 1 through 7 folds every endpoint into the first `span` vertices. PropertyBased has no size ramp. Without the span, a one-vertex graph with a self-loop appeared in about one input in two thousand. With it, one-vertex graphs make up about a seventh of all inputs.

Expected results come from the edge list, not from the library. `GraphSpec` computes Bellman–Ford distances, closures, strong and weak components, minimum forests, brute-force minimum cuts, maximal cliques and relabelings. Several properties are metamorphic instead. They relabel vertices, reverse the graph, change the insertion order or add an edge, then compare the two results.

## Properties

53 tests in 16 suites. 48 draw generated inputs. The other five check fixed examples or enumerate every member of a graph family.

| Area | Properties |
|---|---|
| Shortest paths | Dijkstra matches reference distances. Bellman–Ford and SPFA, and the point-to-point strategies (Dijkstra, uniform A*, bidirectional, Bellman–Ford), return valid shortest routes. Floyd–Warshall and Johnson match all pairs. A contraction hierarchy with a random vertex rank matches the reference. Unweighted distances count edges. Yen returns distinct loopless routes in cost order. Distances ignore insertion order. A reversed view swaps direction. Adding an edge never lengthens a distance. |
| Informed and signed paths | A* with random admissible, often inconsistent, heuristics returns shortest routes. Bellman–Ford, SPFA, Johnson and Floyd–Warshall handle negative edges with potential-shifted weights and no negative cycle. |
| Connectivity | Tarjan and Kosaraju components are mutual reachability classes. DFS, union–find and `isConnected` match weak reachability. Cycle detection, Kahn and DFS agree with reachability. Topological orders respect every arc. Articulation points match vertex deletion. The bipartite check matches an exhaustive two-coloring. |
| Optimization | Kruskal, Prim and Borůvka forests have minimum weight. Ford–Fulkerson, Edmonds–Karp and Dinic flows respect capacity and conservation and equal the minimum cut. Stoer–Wagner finds a global minimum cut. |
| Analysis | Greedy, DSatur and Welsh–Powell colorings are proper. Degree centrality counts outgoing edges. PageRank sums to one. Louvain reports the modularity of its own partition. A smallest-last ordering removes a minimum-degree vertex each time. |
| Advanced | VF2 and both Weisfeiler–Lehman tests accept any relabeling. Bron–Kerbosch lists every maximal clique. Eulerian trails exist exactly when degrees balance. |
| Serialization | JSON, GraphML and DOT reproduce their output after a round trip. |
| Storage | Adjacency list, adjacency matrix, CSR and COO graphs follow a model through up to 40 random additions and removals. After every step the test compares counts, vertices, edges, endpoints and incident edges. |
| Representations | Every graph type follows the laws of the protocols it adopts, described below. |
| Trees and Hamiltonian walks | The DFS, BFS and single-pass tree checks match connectivity and edge count. Backtracking Hamiltonian cycles and paths match exhaustive search. |
| Centrality | Betweenness, raw and normalized, matches an enumeration of shortest routes. Eigenvector centrality is non-negative and scaled to a largest value of one. |
| Events | Dijkstra examines each reachable vertex once, in distance order, finishes it, and reports one outcome for each outgoing edge. |

## Representation laws

`Support/GraphLaws.swift` holds one generic law checker per protocol. Each takes a graph and the edge list it should represent:

- `IncidenceGraph`: the vertices are distinct and complete, every outgoing edge starts at its vertex, `outDegree` counts them, and the outgoing edges are exactly the expected arcs.
- `EdgeListGraph`: `edges()` lists each expected arc once.
- `BidirectionalGraph`: the same for incoming edges and `inDegree`, and `degree` is their sum.
- `EdgeLookupGraph`: `edge(from:to:)` finds an edge exactly for the pairs that have one.
- `AdjacencyGraph`: adjacent vertices are the successors. For bidirectional graphs, a second law expects successors and predecessors, as the protocol's default does.

The laws run against the adjacency list and matrix, and against the reversed, undirected, filtered, complement, memoized, lazy and inline graphs, snapshots, the Cartesian, tensor, strong and lexicographic products, the bipartite view, every graph family up to seven vertices, and grids with every allowed direction set. Each expected edge set comes from the type's documented definition, not from the library.

## Runs

Measured on an Apple M4 Pro (14 cores) with Xcode 26.6 (Swift 6.3.3), while a mutation-testing run shared the machine. Times are Swift Testing's reported duration, which excludes the build.

| Inputs per property | Properties | Generated inputs | Test time |
|---:|---:|---:|---:|
| 100 | 34 | 3,400 | 0.3 s |
| 10,000 | 34 | 340,000 | 34 s |
| 100,000 | first 25 | 2,500,000 | 350 s |
| 100 | all 53 | 4,800 | 0.4 s |
| 10,000 | all 53 | 480,000 | 46 s |

All runs passed on the current library, apart from the known issues below. The slowest properties are the contraction hierarchy, spanning forests, all-pairs paths and clique listing, because their references are brute force.

## Historical bug replay

Each fix commit's `Sources` diff was reverse-applied to the branch, and the suite ran against the reintroduced bug. Eight fixes could be replayed. Two others no longer compile once reverted (`a521bc8`, `c469bb7`), and two conflict with later changes (`7cfac3e`, `405555a`).

The first 25 properties caught three of the eight. The nine later properties in `GapProperties.swift` and the span generator were added after that replay. The suite now catches six at the default 100 inputs.

| Fix | Bug | First 25, 100 inputs | Final suite, 100 inputs | Shrunk input |
|---|---|---|---|---|
| `1dabe7d` | DSatur and Welsh–Powell colored one endpoint of a directed edge | Caught | Caught | 2 vertices, `0→1` |
| `800fb53` | Bidirectional Dijkstra dropped an endpoint from the path | Caught | Caught | 2 vertices, `1→0`, query 1 to 0 |
| `d6b8ac6` | Contraction shortcuts lost shortest routes | Caught | Caught, as a crash | 3 edges, when the process survives |
| `32654b8` | Louvain reported a modularity that did not match its partition | Missed | Caught | 2 vertices, `0→1` |
| `dbcacb6` | Smallest-last ordering kept stale residual degrees | Missed | Caught | 4 vertices, 5 edges |
| `29fa225` | A self-loop on a single vertex was called bipartite | Missed | Caught | 1 vertex, `0→0` |
| `ef1f35e` | A* did not reopen vertices under an inconsistent heuristic | Missed | Missed | 5 vertices, 5 edges, at 100,000 inputs |
| `28626de` | Johnson's negative-cycle report and events after a refactor | Missed | Missed | Not covered |

Notes on the misses and the crash:

- `ef1f35e` needs a better route to arrive after a vertex has closed. Random heuristics produce that at 100,000 inputs but not at 10,000. The verification generator builds the competing arrivals directly.
- `28626de` changed how Johnson reports a disconnected negative cycle and what it emits for an empty graph. The signed properties shift weights by potentials so that no negative cycle exists, and none of them observe events.
- `d6b8ac6` usually ends the test process with SIGBUS, which loses the seed and the shrunk input. One run in three failed cleanly and shrank 10 edges to 3. `Verification/` runs each graph in a worker process and keeps reporting after a crash.
- Before the span generator, `29fa225` was caught only at 10,000 inputs.

## Defects found

The suite records four inconsistencies as known issues with `withKnownIssue`. They pass today and fail once fixed, so a fix shows up as a test to update.

| Area | Finding | Found by |
|---|---|---|
| Hamiltonian | `hasHamiltonianCycle()` and `hasHamiltonianPath()` return `true` when Dirac's or Ore's condition holds. Both read `degree(of:)`, which adds in- and out-degree, so an undirected graph stored in both directions passes with every degree doubled. A path of three vertices reports a Hamiltonian cycle, and a triangle with an isolated vertex reports a Hamiltonian path. | Comparison with exhaustive search |
| Betweenness | With `isDirected: false`, normalization divides by the unordered pair count but sums over ordered pairs. The center of a three-vertex path scores 2, while the documentation promises values in [0, 1]. | Comparison with enumerated routes |
| `MemoizedGraph` | `adjacentVertices(of:)` returns successors only, while its `AdjacencyList` base also returns predecessors. | Representation laws |
| Graph families | Path, cycle, star, wheel, hypercube, ladder and complete bipartite graphs conform to `BidirectionalGraph` but list only successors as adjacent vertices, unlike the protocol default. The documentation does not say which is intended. | Representation laws |

## Mutation survivors

Muter made 1,561 mutants of the library on `feature/mutation-testing`. 406 survived the hand-written tests. Run against each of them, this suite kills:

| Suite | Survivors killed |
|---|--:|
| The 45 tests before the gap properties, 100 inputs | 100 |
| The same, 2,000 inputs | 3 more |
| `MutationGapProperties.swift`, written for the gaps that remained | 6 more |

Most of the 100 fell to the laws for graph families. `Verification/` kills 15 more. The remaining 282 are listed with categories in `Mutation/results/survivors.tsv` on that branch. Most of them change events, equality and hashing, heuristic tie-breaking, or exits that only save work.

## Library notes

- The README's `Generator<T, some Sequence>` return type fails under Swift 6 with "does not conform to 'SendableMetatype'". Return `some SendableSequenceType` instead.
- There is no `flatMap`. An input that depends on another, such as a vertex of the generated graph, is drawn independently and reduced modulo the vertex count.
- Single-input failures print `CustomTestStringConvertible`. Failures with several inputs print the raw tuple, which is long for graphs.
- There is no size ramp. The input distribution must be shaped by hand.
- A crash in the code under test ends the runner before it prints the seed.

## When to use which

Use these properties for fast feedback in `swift test`. 100 inputs for all 53 tests take under half a second, so they fit the normal test loop and CI. Use `Verification/` for crash isolation, crafted families such as the A* competing arrivals, contracts the properties do not state, and a replay corpus. Raise `PROPERTY_ITERATIONS` for a nightly run.
