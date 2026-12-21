# Property-based tests

The [property target](../Tests/GraphsPropertyTests) runs in Swift Testing. With `GRAPHS_PROPERTY_TESTS=1`, the [Swift 6.2 manifest](../Package@swift-6.2.swift) adds `GraphChecks`, `GraphsPropertyTests` and [PropertyBased](https://github.com/x-sheep/swift-property-based) 2.1 for typed generators, shrinking and seed replay. Earlier manifests omit the target.

## One launcher for verification

See [Unified graph verification](../Verification/Overview.md) for runner selection, profiles, prerequisites and replay formats. Run the properties alone with `Verification/run --runner properties --profile quick`. The launcher uses `GRAPHS_PROPERTY_TESTS=only` and all traits to build the property test bundle without the other test suites or snippet executables. `PropertyTesting/check-traits` uses `GRAPHS_PROPERTY_TESTS=1` to include the ordinary suites.

[GraphGen and Built](../Tests/GraphsPropertyTests/Support/GraphSpec.swift) turn random choices into a `GraphSpec`, construct a library graph and map its descriptors back to input IDs. [ShortestPathProperties](../Tests/GraphsPropertyTests/ShortestPathProperties.swift) passes both generated queries and [shared examples](../Tests/GraphChecks/Sources/GraphChecks/PathExample.swift) through the same check. [GraphChecks](../Tests/GraphChecks/README.md) validates each result. The property test reports the discrepancy to Swift Testing so PropertyBased can shrink the failing input.

## Run locally

```sh
GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits --filter GraphsPropertyTests
PROPERTY_ITERATIONS=10000 GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits --filter GraphsPropertyTests
GRAPHS_PROPERTY_TESTS=1 EXHAUSTIVE=full swift test --enable-all-traits --filter Exhaustive
PropertyTesting/check-traits
```

Without `--enable-all-traits` the trait-gated suites compile out and only the remaining suites run. `PROPERTY_ITERATIONS` sets the number of inputs for each property. The default is 100. `EXHAUSTIVE=full` raises the size bound of the bounded-exhaustive checks.

The [property workflow](../.github/workflows/properties.yml) sets the standard budget to 2,000 and runs the larger exhaustive checks nightly and on demand. It also runs the test suite with no traits and with each feature trait and its required dependencies. Pull requests that change the manifests, trait script, launcher, launcher test or workflow run the launcher test and trait checks. The script reads SwiftPM’s manifest and continues after failures, printing each failing command. Together with the full package run, the minimal and single-trait configurations exercise every on/off combination of each pair of independent traits. They do not exhaust higher-order combinations.

See [additional discovery techniques](Discovery.md) for result laws, event reconstruction, client configurations and external solvers.

## Reproduce a trait job

CI distributes the minimal configuration and the alphabetically sorted feature traits across four parallel jobs in round-robin order. For example, `PropertyTesting/check-traits 2 4` runs the second job’s configurations. Omit both numbers to run the whole sweep. Each job reports elapsed time per configuration and has its own SwiftPM build cache. The all-traits property suite runs independently with a separate cache.

## Reproduce a failure

A property that reports through `verify(_:else:)` prints a counterexample: the library type, the call, the shrunk input, the expected and actual answers, the seed, a replay command and a regression test. This report came from the bidirectional Dijkstra mutant that only the certificate checks catch, injected for the demonstration:

```text
bidirectional Dijkstra returned a wrong route from 3 to 7
  representation  AdjacencyList
  call            graph.shortestPath(from: v[3], to: v[7], using: .bidirectionalDijkstra(weight: .nonnegative(.property(\.weight))))
  input           20 vertices; 6→2 w0, 8→6 w0, 3→8 w0, 3→7 w1, 7→6 w0, 2→7 w0, 6→3 w0
  expected        a route of cost 0 (certified distances)
  actual          3 → 7 via edges [3], cost 1
  seed            +hTBUh9nIvqA4fYGQF2iWUIxu68m5BnF0EKcIPJNII0=
  replay          GRAPHS_PROPERTY_TESTS=1 PROPERTY_SEED='+hTBUh9nIvqA4fYGQF2iWUIxu68m5BnF0EKcIPJNII0=' swift test --enable-all-traits --filter 'pointToPointRoutesMatchCertifiedDistances'
  regression test (for Tests/GraphsTests):
      @Test func pointToPointRoutesMatchCertifiedDistancesCounterexample() {
          var graph = AdjacencyList()
          let v = (0 ..< 20).map { _ in graph.addVertex() }
          graph.addEdge(from: v[6], to: v[2]) { $0.weight = 0 }
          ...
          let result = graph.shortestPath(from: v[3], to: v[7], using: .bidirectionalDijkstra(weight: .nonnegative(.property(\.weight))))
          // expected: a route of cost 0 (certified distances)
          // actual:   3 → 7 via edges [3], cost 1
          #expect(result.map { $0.edges.reduce(0.0) { $0 + graph[$1].weight } } == 0)
      }
```

The replay command reruns the failing input and its shrinking without editing a test. `PROPERTY_SEED` also accepts PropertyBased's own `.fixedSeed("…")` hint pasted whole, so properties that still use plain `#expect` replay the same way. An empty or unset `PROPERTY_SEED` uses random inputs. A malformed seed or an all-zero state stops the property with an error. A replay that no longer fails records one extra issue, “A fixed seed was used, but no expectation failure occured”, which confirms a fix. The regression test compiles in `Tests/GraphsTests`, where the `weight` edge property is defined. It failed with the mutant in place and passed once the mutant was reverted.

The seed comes from `Replay.probe`, which every `GraphGen` generator draws first. It reads the random state without consuming it, so the seeds of earlier runs still reproduce their inputs. A property whose second input is also a graph passes `recordsSeed: false` to that generator.

Plain `#expect` properties still print the shrunk input and a seed:

```text
Failure occured with input GraphSpec(1 vertices; 0→0:0).
   (shrunk down from GraphSpec(1 vertices; 0→0:3 0→0:8 0→0:8 0→0:0 0→0:2 0→0:5) after 7 iterations)
Add `.fixedSeed("Wfn66bMYzI3NZug4Ki8iBPP1mzWvWRkgO4K7aNV9I6k=")` to the Test to reproduce this issue.
```

## Inputs

`GraphGen.graph` produces directed multigraphs with up to seven vertices, 14 edges and weights from 0 through 9. Loops and parallel edges are on unless a property turns them off. Up to two isolated vertices are added after the highest endpoint, so shrinking an edge also shrinks the vertex count.

A uniform span from 1 through 7 folds every endpoint into the first `span` vertices. PropertyBased has no size ramp. Without the span, a one-vertex graph with a self-loop appeared in about one input in two thousand. With it, one-vertex graphs make up about a seventh of all inputs.

The [reference calculations](../Tests/GraphChecks/Sources/GraphChecks/Reference.swift) work directly on the input edge list. The [shortest-path reference](../Tests/GraphChecks/Sources/GraphChecks/ShortestPaths.swift) uses bounded walks to derive independent distances. Metamorphic checks compare related inputs after relabeling vertices, reversing the graph, changing insertion order or adding an edge.

## Properties

The suite includes generated properties, [checker tests](../Tests/GraphsPropertyTests/GraphChecksTests.swift), fixed regressions, [bounded enumeration](#bounded-exhaustive-checks) and [certificates](#certificate-checks). Run `GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits --filter GraphsPropertyTests` for the current counts.

| Area | Properties |
|---|---|
| [Rounded route costs](../Tests/GraphsPropertyTests/RoundedRouteProperties.swift) | For every vertex pair, enumerate loopless routes and add each route’s edge costs in travel order. Bidirectional Dijkstra and both prepared and JSON-restored contraction hierarchies must report the minimum and return a path with that exact cost. Generated graphs vary the scale, vertex ranks and extra edges around two competing routes whose order reverses when additions are regrouped. |
| Shortest paths | Dijkstra matches reference distances. Bellman–Ford and SPFA, and the point-to-point strategies (Dijkstra, uniform A*, bidirectional, Bellman–Ford), return valid shortest routes. Floyd–Warshall and Johnson match all pairs. A contraction hierarchy with a random vertex rank matches the reference, as do current JSON snapshots and older unversioned and version 2 snapshots with missing shortcuts. Unweighted distances count edges. Backtracking Dijkstra lists every cheapest loopless route once, to a vertex or to every vertex that meets a condition. Dijkstra and uniform A* searching until a condition end at a nearest match. Uniform-cost search visits each reachable vertex once by distance. Dial's bucket distances match the reference and settle each vertex once. Yen returns distinct loopless routes in cost order, and they cost as much as the cheapest k loopless routes. `allPaths` lists every loopless route once, within `maxLength` edges when given. Distances ignore insertion order. A reversed view swaps direction. Adding an edge never lengthens a distance. |
| Expansion limits | At every budget, BFS, Dijkstra and uniform-cost search expose only settled routes and distances. The reference checks costs without breaking ties, validates each route against the original edges and counts expansions up to the nearest goal. Fixed examples cover a tentative zero-cost label and a stale queue entry after a better parallel edge. |
| Informed and signed paths | A* with random admissible, often inconsistent, heuristics returns shortest routes. Bellman–Ford, SPFA, Johnson and Floyd–Warshall handle negative edges with potential-shifted weights and no negative cycle. |
| [Signed route costs](../Tests/GraphsPropertyTests/SignedRouteProperties.swift) | Floyd–Warshall must agree with exhaustive route enumeration for every vertex pair in a directed acyclic graph. Vary vertex insertion order, parallel edges and the scale of positive and negative costs. Check the original edges of each returned path in travel order, including cases where adding a small cost between two opposite costs loses it to rounding. |
| Connectivity | Tarjan and Kosaraju components are mutual reachability classes. DFS, union–find and `isConnected` match weak reachability. Cycle detection, Kahn and DFS agree with reachability. Topological orders respect every arc. On DAGs, both label propagation APIs preserve every route by edge ID. Path counts and minimum and maximum costs match enumeration from each source, including parallel edges and signed weights. Articulation points match vertex deletion. Bridge membership matches deletion of one original edge from either orientation. The bipartite check matches an exhaustive two-coloring. `bipartition()` separates the ends of every edge in either direction, with the first vertex of each weak component on the left. |
| Optimization | Kruskal, Prim and Borůvka forests have minimum weight. Ford–Fulkerson, Edmonds–Karp and Dinic flows respect capacity and conservation and equal the minimum cut. Stoer–Wagner finds a global minimum cut and recognizes every crossing incidence. Successive Shortest Paths flows carry a residual-network certificate, and shifting costs by vertex potentials changes the optimum by exactly the flow times p(t) − p(s). |
| Analysis | Greedy, DSatur and Welsh–Powell colorings are proper. Sequential coloring is first fit along its ordering, whether built in, observed or custom. Degree centrality counts outgoing edges. PageRank sums to one, and personalized PageRank is the fixed point of its model, with invalid weights rejected. Louvain reports the modularity of its own partition. A smallest-last ordering removes a minimum-degree vertex each time, on undirected views and on directed graphs. Read backward, a Reverse Cuthill–McKee ordering is a breadth-first search of each component from a minimum-degree vertex, enqueuing neighbors by increasing degree, on directed graphs and undirected views alike. Closeness is (n − 1) over the sum of distances, or 0 for a vertex that reaches not every other vertex. |
| Advanced | VF2 and both Weisfeiler–Lehman tests accept any relabeling. On relabeled pairs with degree-preserving arc swaps, about a quarter of them not isomorphic, they agree with a backtracking search. Bron–Kerbosch lists every maximal clique. Eulerian trails exist exactly when degrees balance. |
| Planarity | The Left–Right embedding carries a certificate: a rotation system whose traced faces satisfy Euler's formula, or a K5 or K3,3 subdivision inside the graph. The Euler-formula test agrees with it, and Chrobak–Payne drawings have no crossings and stay on the (2n − 4) × (n − 2) grid. Inputs are dense graphs on up to nine vertices, about one in seven of them non-planar, and triangulated grids of up to 36 vertices with extra edges. |
| Serialization | JSON, GraphML and DOT reproduce their output after a round trip. Vertex names with quotes, backslashes, separators, arrows, braces, keywords, control characters and non-ASCII text survive every format. DOT ignores comments of every style, attribute blocks with `;` or `,` between attributes, and default statements in any letter case and spacing. Property values, including NaN, infinities, −0 and text that XML must escape, survive JSON and GraphML, read back through Foundation's parsers. |
| Generation | Erdős–Rényi, Watts–Strogatz and Barabási–Albert run on generated sizes, parameters and random streams that start with scripted values, a quarter of them 0 and a quarter `UInt64.max`, then continue with SplitMix64. Erdős–Rényi joins each pair at most once, none at probability 0 and all at 1. Watts–Strogatz builds its ring lattice at rewiring probability 0 and keeps its edge count without self-loops or repeated pairs. Barabási–Albert attaches vertex i to min(i, `averageDegree`) distinct earlier vertices. |
| Storage | Adjacency list, adjacency matrix, CSR and COO graphs follow a model through up to 40 random additions and removals. After every step the test compares counts, vertices, edges, endpoints and incident edges. `BipartiteAdjacencyList` follows a model through random additions, removals and partition moves, including steps on removed vertices, and keeps every edge between its two partitions. |
| Representations | Every graph type follows the laws of the protocols it adopts, described below. |
| Wrappers | A filter that accepts everything, `memoized()`, `reversed()` and computed vertex and edge properties each wrap `graph.undirected()` and give its answers: cycles, trees, connectivity, bipartiteness, Eulerian walks, topological order, weak and strong components, cut vertices and bridges, cliques, smallest-last ordering and colorings. The same holds for those wrappers, with `reversed().reversed()`, around a directed adjacency list. |
| Determinism | 34 algorithms with ordered results give the same result on repeated calls on the same graph, with storage allocated between calls: colorings, orderings, cliques, components, communities, centralities, walks, spanning trees, the minimum cut, paths, flows, isomorphism mappings and planar embeddings. |
| Forest queries | Cut edges in a BFS tree with parallel alternatives and signed costs. Compare the filtered view and its rebuilt forest with parent walks for every pair. Check roots, subtrees, heights, ancestors, hop totals, path positions, path sums and one cost lookup per retained edge. |
| Trees and Hamiltonian walks | The DFS, BFS and single-pass tree checks match connectivity and edge count. Backtracking Hamiltonian cycles and paths match exhaustive search, and so do `hasHamiltonianCycle()` and `hasHamiltonianPath()` on dense directed graphs with loops and parallel arcs. The degree-based, random and nearest-neighbor heuristics find a path, a path from a source, a path between two vertices and a cycle exactly when enumeration finds one. |
| Centrality | Betweenness, raw and normalized, matches an enumeration of shortest routes. With `isDirected: false` on a graph stored in both directions, it counts each unordered pair once. Eigenvector centrality is non-negative and scaled to a largest value of one. |
| [Repeated searches](../Tests/GraphsPropertyTests/RepeatedSourceProperties.swift) | On single-pass graphs, repeated BFS and Dijkstra agree with independent hop and cost oracles for every pair. Projected rows preserve paths and explicit infinite distances. |
| Result laws | Related component, clique, topological order and community results obey equality and hashing laws. |
| Events | Successive Shortest Paths updates reconstruct the original edge flows, conservation and cost after every augmentation. Dijkstra examines each reachable vertex once, in distance order, finishes it, and reports one outcome for each outgoing edge. DFS events are replayed against an independent state: discoveries and finishes nest, and each examined edge is classified once as tree, back, forward or cross, as its target's state requires. |
| [Johnson’s reweighting](../Tests/GraphsPropertyTests/JohnsonPotentialProperties.swift) | Attach a three-edge route to an arbitrary entry vertex. Its costs sum to zero in travel order because the middle unit rounds away. A direct edge to the same entry costs one. Compare every downstream distance and returned route with integer distances from the entry in the original graph. |
| Reusing routes | Generated reads and invalidations exercise a cache of searches and a cache of paths per origin. A timestamp model predicts search starts and path reads at both capacity limits. Hop counts and original edge IDs check each returned path, and examination events check that searches resume. |
| Traversals | BFS lists the reachable vertices by distance and examines every edge in adjacency order. Preorder and postorder match the DFS events. Depth-limited DFS and iterative deepening reach exactly the vertices within the bound, and iterative deepening lists them by distance. Traversal policies confine BFS, DFS and both bounded searches to the allowed edges. Materializing a lazy graph with any traversal keeps each edge between discovered vertices once. |
| Orbits | First-visit and Floyd orbit detection on random successor tables record the walk to its first repeat, the step where the cycle starts and one event per vertex, and the subscript repeats the walk for any number of steps. |

## Representation laws

`Support/GraphLaws.swift` holds one generic law checker per protocol. Each takes a graph and the edge list it should represent:

- `IncidenceGraph`: the vertices are distinct and complete, every outgoing edge starts at its vertex, `outDegree` counts them, and the outgoing edges are exactly the expected arcs.
- `EdgeListGraph`: `edges()` lists each expected arc once.
- `BidirectionalGraph`: the same for incoming edges and `inDegree`, and `degree` is their sum.
- `EdgeLookupGraph`: `edge(from:to:)` finds an edge exactly for the pairs that have one.
- `AdjacencyGraph`: adjacent vertices are the successors. For bidirectional graphs, a second law expects successors and predecessors, as the protocol's default does.

The laws run against the adjacency list and matrix, and against the reversed, undirected, filtered, complement, memoized, lazy and inline graphs, snapshots, the Cartesian, tensor, strong and lexicographic products, the bipartite view, every graph family up to seven vertices, and grids with every allowed direction set. Each expected edge set comes from the type's documented definition, not from the library.

[Filter retry checks](../Tests/GraphsPropertyTests/FilterRetryProperties.swift) give the center of a four-edge star a single iterator. For each of the 16 subsets of visible edges, the predicate cancels at each of the four positions. The interrupted read must publish no row or match. Retrying from the parent task must recover every visible edge in order after opening the input exactly once. The check covers lookup and traversal through selections, computed properties, validated views, nested caches, reversal and sorting in both directions. To isolate eviction, the nested checks read a leaf through a one-vertex inner cache between cancellation and retry. The outer cache still holds the center.

[Single-pass lookup checks](../Tests/GraphsPropertyTests/SinglePassLookupProperties.swift) give each vertex one iterator per direction. They compare memoized views with the original edge positions, breaking sort ties by input position and choosing the first visible parallel edge for each destination. Incoming rows keep their original order. Each graph runs through both orders of filtering and sorting, forward and reversed, starting with lookup, outgoing degree or incoming degree. The suite combines generated multigraphs, the original failing seed and 631 graphs with up to two vertices. A single loop is enough to catch a lookup that consumes the row before traversal.

[Paired lookup checks](../Tests/GraphsPropertyTests/PairedLookupProperties.swift) expand each stored link into two orientations. The fixture has a repeated descriptor, a reciprocal link, a loop and a third endpoint. Each row is an array that the graph supplies only once. The check covers all 256 orientation masks, eight vertex subsets and nine ordered endpoint pairs, with and without sorting and reversal. In each of the 73,728 cases it looks up an edge, reads both directions and repeats the lookup. A reversed lookup swaps the endpoints and keeps the original tie order.

## Bounded-exhaustive checks

`ExhaustiveProperties.swift` checks every small graph instead of a sample, following the small-scope hypothesis: most defects show up on some small input. Graphs come in order of vertex count, then edge count, and each check stops at its first failure, so a report names a smallest counterexample.

| Graphs | Default | `EXHAUSTIVE=full` |
|---|--:|--:|
| Simple directed graphs: with loops up to 3 vertices, and in full also loopless on 4 | 531 | 4,627 |
| Loopless weighted graphs up to 3 vertices, weights 0 and 2, or in full 0, 1 and 3 | 740 | 4,114 |
| Multigraphs with loops and two parallel edges per pair, up to 2 vertices, or in full 3 | 85 | 19,768 |

The checks cover the representation laws for the adjacency list, its reversed and undirected views and the adjacency matrix; strong and weak components; cycles and topological orders; cut vertices, bipartiteness and trees; Hamiltonian searches; maximal cliques; isomorphism under two relabelings; colorings; betweenness; distances from every source by six strategies; routes between every pair by four strategies; spanning forests; maximum flows between every pair; and Stoer–Wagner.

[Planarity checks](../Tests/GraphsPropertyTests/ExhaustivePlanarityChecks.swift) enumerate all 1,100 labeled simple graphs through five vertices. Each input includes loops and both orientations of each edge to exercise the simple projection. The checker traces the rotations independently, compares face counts and checks Euler's formula per component. For a nonplanar answer it verifies a subdivision of K₅ or K₃,₃ in the input. The full sweep includes six vertices, covering 33,868 graphs with 698 nonplanar cases. Failures report the vertex count and a mask where bit `u * (u - 1) / 2 + v` selects edge `(u, v)` for `u > v`.

```sh
GRAPHS_PROPERTY_TESTS=1 EXHAUSTIVE=full swift test --filter ExhaustivePlanarityChecks
```

[Single-pass tree checks](../Tests/GraphsPropertyTests/ExhaustiveSinglePassTreeChecks.swift) cover labeled graphs with loops and parallel edges. They try forward and reverse vertex order with stored counts and with counts computed by consuming the listings. The default query, DFS, BFS and single-pass DFS must agree without reopening any listing. This covers 597 graphs by default and 23,864 in full.

A nonempty tree must have exactly one fewer edge than vertices. Given that edge count, the directed graph is a tree if some vertex reaches every vertex. The undirected view is a tree if it is connected. The checks compute reachability and weak components directly from the input arcs.

Two results:

- The smallest counterexamples for the Hamiltonian defect below: `hasHamiltonianCycle()` on the path 1–0–2, and `hasHamiltonianPath()` on the two disjoint edges 0–3 and 1–2, both stored in both directions. Random testing had shrunk the second to a triangle with an isolated vertex. While fixing the defect, the check was widened from undirected graphs to every directed graph, and it found a smaller one: a single arc 0→2 beside a loop at vertex 1, which met Ore's condition because the loop counted twice toward the degree.
- For a graph with no vertices, `isConnected()` and all three `isTree` strategies return `true`. This agrees with the empty graph convention documented by `isTree()`.

## Certificate checks

`CertificateProperties.swift` follows the certifying-algorithms approach of McConnell, Mehlhorn, Näher and Schweitzer. A checker proves one result optimal without a reference solution:

| Result | Certificate |
|---|---|
| Distances from one source: Dijkstra, Bellman–Ford, SPFA, Floyd–Warshall, Johnson | Every arc satisfies d(v) ≤ d(u) + w, and every finite distance is reached from the source over arcs where equality holds. |
| Routes between two vertices: Dijkstra, A*, bidirectional Dijkstra | A valid walk whose cost equals the certified distance. |
| Maximum flows: Ford–Fulkerson, Edmonds–Karp, Dinic | Capacities and conservation hold, and the residual graph has no path from source to sink. |
| Spanning forests: Kruskal, Prim, Borůvka | The forest spans every component, and no other edge is lighter than the heaviest forest edge on its cycle. |
| Global minimum cut: Stoer–Wagner | Its weight equals the smallest certified maximum flow from one vertex to each other vertex. |
| Strong components: Tarjan, Kosaraju | Each component is strongly connected, and the graph of components is acyclic. |
| Bipartite matching: Hopcroft–Karp | A vertex cover of the same size exists (König). |

The checkers run in about linear time, so these properties use graphs with up to 60 vertices and 360 edges, beyond the exponential references. One such graph costs as much as hundreds of small ones, so the seven properties on large graphs draw a fifth of `PROPERTY_ITERATIONS`, at least 20. Hopcroft–Karp had no property before.

The checkers are now the trusted part, so `checkersAcceptReferenceAnswersAndRejectWrongOnes` tests them in both directions. They must accept the reference answers and reject distances off by one, an empty flow when a positive flow exists, heavier spanning forests, forests missing an edge and split components. That test and every certificate check pass on the current library.

Size matters here. A mutant that reverses the priority-queue order in bidirectional Dijkstra survived the hand-written tests, 2,000 random graphs of up to 7 vertices, and every weighted graph and multigraph up to 3 vertices. The certificate check caught it on a 29-vertex graph and shrank it to 6 vertices: from vertex 4 to vertex 1 the arcs 4→0→3→2→1 cost 0, and the mutant returned 4→0→1 at cost 1. The failure needs a long chain of cheap arcs beside a short costly one. At the default 20 inputs the check caught it in each of 10 further runs, with shrunk graphs of 7 to 21 vertices.

## Formal verification

No deductive verifier or model checker takes Swift source. [SMACK](https://par.nsf.gov/servlets/purl/10188486) reads Swift through LLVM IR, but such tools do not model Swift's runtime: reference counting, generic metadata and existentials. Proving this library's implementations directly is therefore not practical. The options that remain, from cheapest:

1. Bounded-exhaustive checks run the real code on every input up to a size bound. They are the testing counterpart of bounded model checking: complete within the bound, silent beyond it.
2. Certificate checks verify every individual result on inputs of any size. They need no prover.
3. Proving the checkers. Each checker rests on a textbook lemma. Alkassar, Böhme, Mehlhorn and Rizkallah [verified LEDA's checkers](https://link.springer.com/doi/10.1007/s10817-013-9289-2) for shortest paths, connectivity and matching in Isabelle/HOL. The same proofs in Lean 4 or Isabelle, with the Swift checkers kept equal to the proven definitions, would make every accepted result formally justified. No prover is installed on this machine, so this step was not attempted.
4. Verified reference models. Reference algorithms written and proven in Dafny could serve as oracles, but Dafny does not compile to Swift, so the tests would have to call them across a process boundary.

The property suite runs options 1 and 2. Option 3 is the next step if formal assurance is needed. It covers the small checkers rather than the large implementations.

## Runs

Measured on an Apple M4 Pro (14 cores) with Xcode 26.6 (Swift 6.3.3). The first five rows ran while a mutation-testing run shared the machine, the next ten on an idle machine, and the last two while other builds shared it. Times are Swift Testing's reported duration, which excludes the build.

| Inputs per property | Properties | Generated inputs | Test time |
|---:|---:|---:|---:|
| 100 | 34 | 3,400 | 0.3 s |
| 10,000 | 34 | 340,000 | 34 s |
| 100,000 | first 25 | 2,500,000 | 350 s |
| 100 | all 53 | 4,800 | 0.4 s |
| 10,000 | all 53 | 480,000 | 46 s |
| 100 | all 77 | 5,140, plus 1,356 enumerated graphs | 2.0 s |
| 10,000 | all 77 | 514,000, plus 1,356 enumerated graphs | 150 s |
| 100 | all 79 | 5,340, plus 1,356 enumerated graphs | 3.5 s |
| 10,000 | all 79 | 534,000, plus 1,356 enumerated graphs | 225 s |
| 100 | all 93 | 6,740, plus 1,356 enumerated graphs | 2.9 s |
| 10,000 | all 93 | 674,000, plus 1,356 enumerated graphs | 225 s |
| 100 | all 99 | 7,340, plus 1,356 enumerated graphs | 2.8 s |
| 10,000 | all 99 | 734,000, plus 1,356 enumerated graphs | 234 s |
| 100 | all 111 | 8,540, plus 1,356 enumerated graphs | 2.8 s |
| 10,000 | all 111 | 854,000, plus 1,356 enumerated graphs | 227 s |
| 100 | all 114 | 8,840, plus 1,356 enumerated graphs | 3.2 s |
| 10,000 | all 114 | 884,000, plus 1,356 enumerated graphs | 267 s |

These runs predate the adjacency fixes described below. At 100 inputs the certificate checks take most of the time. At 10,000 the slowest is `hamiltonianDefaultsMatchExhaustiveSearch` (225 s): the library's backtracking search explores a neighbor once per parallel arc, and the property's dense graphs have many. Stoer–Wagner and all-pairs distances on large graphs follow (150 to 175 s, in parallel). `EXHAUSTIVE=full` adds about half a minute. The package's whole `swift test --enable-all-traits` goes from 3.8 s to 5.6 s with this target.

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

The initial campaign found 26 defects and a documentation error. Further checks exercised Unicode and Windows line breaks in DOT and compared adjacency before and after memoization. The examples below are covered by native regression tests.

| Area | Finding | Found by | Status |
|---|---|---|---|
| Bridge and cut lookup | With a single edge 0 → 1, only one of its two incidences was recognized by `isBridge` and `isCutEdge`. | Deleting each edge and checking both incidences against the result | Fixed in `f9d9b9a` |
| Community equality | With identical partitions, the scores 0, 0.75e-9 and 1.5e-9 violated transitivity. | Equality and hashing laws | Fixed in `3898624` |
| Hamiltonian | `hasHamiltonianCycle()` and `hasHamiltonianPath()` returned `true` when Dirac's or Ore's condition held. Both checks read `degree(of:)`, which adds in- and out-degree and counts loops and parallel arcs, while the search behind them follows arcs. A path of three vertices stored in both directions reported a Hamiltonian cycle, and a triangle with an isolated vertex reported a Hamiltonian path. | Comparison with exhaustive search | Fixed in `496b3a9`: the checks use the directed forms of the theorems (Ghouila-Houri and Woodall) over distinct successors and predecessors |
| Betweenness | With `isDirected: false`, the sums over ordered pairs were not halved, and normalization divided them by the unordered pair count. The center of a three-vertex path scored 2, while the documentation promises values in [0, 1]. | Comparison with enumerated routes | Fixed in `1e86ece`: each unordered pair counts once |
| DOT reader | The reader split its input at every semicolon and took the first brace as the body, even inside quoted names. A vertex named `a;b` came back as several vertices and stray edges. | Round trips of generated vertex names | Fixed in `7acb172` |
| DOT writer | Names were bare unless they held a space, a quote or a backslash. Empty names, tabs, newlines, `node`, `a->b` and `[a]` were dropped or split into extra edges on reading. | Round trips of generated vertex names | Fixed in `1a41d59`: only ASCII identifiers that are not keywords, and numbers, stay bare |
| GraphML writer | Vertex ids, edge endpoints and key names were not escaped. A vertex named `a"b`, `<` or `&` made output no XML parser accepts, and tabs or line breaks in an id came back as spaces. | Round trips of generated vertex names | Fixed in `14034c7`; characters XML 1.0 cannot hold throw `encodingFailed` |
| DOT reader | The documentation says comments are ignored, but the words of `//`, `/* */` and `#` comments became vertices and edges. One `//` line turned a one-vertex graph into six vertices and four edges. | Comments inserted into written graphs | Fixed in `4564947` |
| JSON writer | Property values went straight to `JSONSerialization`, which stops the process with an Objective-C exception on values it cannot write. A NaN or infinite weight, or any struct value, crashed the caller. | Property values in both formats | Fixed in `44de1f3`: values pass through `JSONEncoder`, and unwritable ones throw |
| GraphML writer | Vertex and edge keys were both numbered from `d0`. Readers look keys up by id, so a vertex label was read as an edge weight. | Property values read back through `XMLParser` | Fixed in `57a14ac` |
| `BipartiteAdjacencyList` | `move(vertex:to:)` recorded a partition for any descriptor, so moving a removed vertex put it back into `leftPartition()` or `rightPartition()`. | Model of random steps | Fixed in `03cd4f0`: the move does nothing |
| `BipartiteAdjacencyList` | Every neighbor of a vertex is in the other partition, so after `move(vertex:to:)` each of its edges joined one partition, which `addEdge` forbids. Shrunk to: add `v0` on the left and `v1` on the right, add `v0 → v1`, move `v1` to the left. | Model of random steps | Fixed in `45d7250`: a move to the other partition removes the vertex's edges, as the protocol now documents |
| DOT reader | Graphviz separates attributes with `;` as well as `,`, but statements were split at every unquoted semicolon, so `a [color=red; style=dashed]` added a vertex `style=dashed]`. Default statements were recognized only as `graph`, `node` or `edge` followed by a space, so `node[shape=box]` and `NODE [color=red]` each added a vertex named after the keyword. | Generated graphs with attribute blocks and default statements inserted | Fixed in `50c65f1` and `cd4909f` |
| Watts–Strogatz | Below average degree 2 the lattice looped over `1 ... 0`, which traps: `randomSmallWorldGraph(vertexCount: 4, averageDegree: 1)` crashed. On a ring of at most `averageDegree` vertices the lattice wrapped onto self-loops and repeated pairs: one vertex at average degree 2 got a loop. Rewiring drew any other vertex, so on a triangle with rewiring probability 1, edge 0→1 moved onto the existing pair 0–2. | Generated sizes, degrees and random streams | Fixed in `af28d7d`, `8a0f4da` and `5806893` |
| Barabási–Albert | Each new vertex drew its targets with replacement, so with average degree 2, vertex 2 of three attached to vertex 0 twice. | Generated sizes, degrees and random streams | Fixed in `79efad8` |
| Erdős–Rényi, Watts–Strogatz | Both compared a draw from the closed range `0 ... 1` with the probability. A generator's largest value maps to exactly 1, so at probability 1 Erdős–Rényi left out a pair and Watts–Strogatz skipped a rewiring. Shrunk to two vertices and the single random value `UInt64.max`. | Scripted random streams | Fixed in `e751d9e` |
| Reverse Cuthill–McKee | The documentation says the search starts from a vertex of minimum degree, but each component started at its first vertex. On the path 1–0–2 it started in the middle and returned an ordering of bandwidth 2 instead of 1. Two unit tests had pinned that ordering and now expect the bandwidth-1 one. | Replay of the documented search | Fixed in `e7a1d36` |
| `LazyIncidenceGraph` | `materialize(from:using:)` copied the edges the traversal reported, and strategies report different edges: iterative deepening repeats the tree edges of every pass and skips loops, and best-first reports tree edges only. A vertex with a loop came out with no edge, and on the successor table `[[1, 2], [2], [2]]` iterative deepening gave 5 edges and best-first 2 instead of 4. | Materializing generated graphs with every traversal | Fixed in `522738f`: the list takes each outgoing edge between two visited vertices |
| Sequential coloring | Each vertex was compared only with its successors, so the later end of a one-way edge took the earlier end's color: `a → b` gave both ends color 0 with `.reverseCuthillMcKee()`. | First fit along the ordering | Fixed in `1f5bb90`: neighbors in both directions, as in greedy, DSatur and Welsh–Powell |
| Sequential coloring | The ordering was cast to the two built-in types, and anything else, a custom ordering or `.smallestLastVertex().observing { _ in }`, was silently replaced by the vertex-list order. | First fit along the ordering | Fixed in `4afd86b`: the stored ordering is opened and called |
| `GraphColoring.chromaticNumber` | Documented as the minimum number of colors, but it returns the coloring's own count. Greedy coloring of the path a–b–c–d listed a, d, b, c reports 3. | A probe after the coloring properties | Documentation fixed in `4f212bb`; the name is a decision below |
| `FilteredGraphView` | A filtered undirected view dropped `UndirectedIncidenceGraph`, the marker that cycle detection, the DFS tree check, Hierholzer and smallest-last ordering use to treat both incidences of an edge as one. On `graph.undirected().filterVertices { _ in true }` the edge a–b counted as a cycle, and the Eulerian path of one loop walked it twice. | A probe of the views, then pass-through wrappers | Fixed in `8b982ff`: the view forwards the base's edge identity |
| Clique detection | Bron–Kerbosch read each vertex's successors only, so with one-way edges the neighbor relation was not symmetric and the result followed set iteration order. On the path 2 → 0 → 1 the adjacency list reported `[[0, 2], [1]]`, a filtered view `[[0, 1]]` and a memoized one `[[0, 1], [0, 2]]`. | Pass-through wrappers of a directed graph | Fixed in `185935b`: an edge joins its ends in either direction, as in the colorings |
| Clique detection | Candidates and pivot ties came from set iteration order, which follows storage addresses, so the same call listed the cliques, and the vertices in each, in an order that changed between calls; so did which maximum clique `maximumCliques` put first. | A probe after the clique fix, then repeated calls | Fixed in `61cc700`: candidates and pivot ties in vertex-list order |
| Stoer–Wagner | Each phase started from `activeVertices.first` and broke connectivity ties in dictionary order, so among equally light cuts the one returned changed between calls. On the separate edges 0–1 and 2–3, `partitionA` was {0, 1} on some calls and {2, 3} on others. | Repeated calls | Fixed in `18b3cf8`: phases start from, and ties go to, the earliest vertex |
| Louvain | Communities were collected with `Dictionary(grouping:)` and listed in dictionary order, so the same call numbered them differently between calls, and `communityIndex(for:)` with them. | Repeated calls, 1 graph in about 15,000 | Fixed in `1aa7a83`: communities listed by their first vertex |
| Union–find components | Components were grouped in a dictionary keyed by root and listed in dictionary order: two vertices with a loop at 1 gave `[[1], [0]]`, then `[[0], [1]]`. | Repeated calls, when run beside the other suites | Fixed in `7af8eb8`: components listed by their first vertex |
| `MemoizedGraph` | One edge 0 → 1 lost the predecessor of 1 after memoization. Two parallel edges repeated the neighbor of 0. | Representation laws | Fixed by caching the base adjacency sequence and clearing it on invalidation. |
| Directed graph families | The original law required both successors alone and neighbors in both directions. A single edge 0 → 1 makes those expectations conflict. | Representation laws | Check adjacent vertices against successors. Check predecessors and successors independently against the family's definition. |
| DOT identifiers and line breaks | A combining accent alone as the name of a vertex with a loop produced three vertices. A CRLF inside a two-vertex graph produced four. | Serialization properties | Fixed by reading delimiters as Unicode scalars. |

Areas checked without finding a defect: planarity and planar drawings, minimum-cost flow, isomorphism on look-alike pairs, Yen and `allPaths`, BFS, DFS and depth-bounded traversals, closeness and personalized PageRank, orbits, backtracking Dijkstra, searches until a condition, uniform-cost search, Dial's distances, heuristic Hamiltonian search and contraction hierarchy snapshots. Each of those properties was confirmed by injecting a bug into the library, watching the property fail on a small graph, and reverting.

Five behaviors need a decision, so the properties follow the library:

- `allPaths(from: v, to: v)` lists the cycles through `v` and not the empty route, as `AllPathsTests` specifies, while `shortestPath(from: v, to: v)` returns the empty route and Yen returns no routes.
- `TraversalResult.edges` means something different per strategy. On the arcs 0→1, 1→2, 0→2 from 0, BFS and DFS list every examined edge `[0→1, 0→2, 1→2]`, depth-limited DFS lists tree edges including re-opened ones, best-first lists tree edges `[0→1, 0→2]`, and iterative deepening lists the tree edges of every pass, `[0→1, 0→2, 0→1, 1→2, 0→2]`. Unit tests fix the DFS and depth-limited meanings; the repeats from iterative deepening are not tested and are likely unintended. `materialize(from:using:)` no longer depends on them.
- Barabási–Albert's `averageDegree` is documented as the target average degree, but each new vertex attaches to that many earlier vertices and each edge counts toward two degrees, so graphs have about twice the target. At average degree 4, 50 vertices get 190 edges, an average degree of 7.6. Watts–Strogatz meets its target exactly, and both count degree as `degree(of:)` does.
- Both connected component strategies now find weak components. The traversal-based `isConnected(using:)` checks reachability from a start vertex. With vertices [0, 1] and edge 1 → 0, the default traversal starting at 0 cannot reach 1.
- `GraphColoring.chromaticNumber` now documents that it is the coloring's own count, an upper bound on the chromatic number. The name still promises the minimum; deprecating it in favor of `colorCount` would make that explicit.

## Mutation survivors

The [file-by-file sample at 072227ba](../Verification/Mutations/Sampling.md) separates
assertions, crashes and timeouts. Its [case list](../Verification/Mutations/sample.tsv)
records the first detecting layer and the outcome of replaying new tests.

### Earlier full campaign

Muter made 1,561 mutants of the library on `feature/mutation-testing`. 406 survived the hand-written tests. Run against each of them, this suite kills:

| Suite | Survivors killed |
|---|--:|
| The 45 tests before the gap properties, 100 inputs | 100 |
| The same, 2,000 inputs | 3 more |
| `MutationGapProperties.swift`, written for the gaps that remained | 6 more |
| `ExhaustiveProperties.swift`, default sizes, against all 406 | none more |
| The same with `EXHAUSTIVE=full`, against the 87 left in the code it exercises | none more |
| `CertificateProperties.swift`, against the 282 left | 1 more |

Most of the 100 fell to the laws for graph families. `Verification/` kills 15 more. The default exhaustive sizes kill 9 of the 406, all of them also killed above. The certificate checks kill the bidirectional Dijkstra mutant described under certificate checks. The remaining 281 are listed with categories in `Mutation/results/survivors.tsv` on that branch. Most of them change events, equality and hashing, heuristic tie-breaking, or exits that only save work.

## Library notes

- The README's `Generator<T, some Sequence>` return type fails under Swift 6 with "does not conform to 'SendableMetatype'". Return `some SendableSequenceType` instead.
- There is no `flatMap`. An input that depends on another, such as a vertex of the generated graph, is drawn independently and reduced modulo the vertex count.
- Single-input failures print `CustomTestStringConvertible`. Failures with several inputs print the raw tuple, which is long for graphs.
- There is no size ramp. The input distribution must be shaped by hand.
- A crash in the code under test ends the runner before it prints the seed.

## When to use which

Use `Verification/run --runner properties --profile quick` for fast feedback. Use `PROPERTY_ITERATIONS=10000` and `EXHAUSTIVE=full` for a longer local campaign. Use `Verification/` for crash isolation, crafted families such as the A* competing arrivals, contracts the properties do not state, and a replay corpus.

## Repeatable fault checks

The [known fault checks](../Verification/Mutations/README.md) exercise a fixed set of implementation
defects on each relevant PR. Use their per-fault results to track regressions between larger mutation campaigns.
