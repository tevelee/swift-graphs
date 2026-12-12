# Generated algorithm verification

The standalone SwiftPM package checks public Graphs algorithms against independent reference calculations. Each **scenario** registers a stable replay ID, a Swift input type, a generator, and a correctness check. Each **worker operation** runs an algorithm with a fresh fixture. Several scenarios can exercise the same worker operation.

| Target | Responsibility |
|---|---|
| [VerificationEngine](Sources/VerificationEngine) | Runs registered scenarios, seeds their generators, isolates worker processes, replays cases, and writes findings. The target depends only on the Swift standard library and system frameworks. |
| [VerificationModel](Sources/VerificationModel) | Defines the graph wire types and the shared catalog of built-in algorithms and input profiles. |
| [GraphVerification](Sources/GraphVerification) | Supplies graph generators, independent reference checks, graph reduction, and failure descriptions. |
| [GraphProbe](Sources/GraphProbe) | Builds fixtures and calls the public Graphs APIs with the Full trait. |
| [GraphVerifier](Sources/GraphVerifier/main.swift) | Selects the scenario registry, worker executable, and permanent case directory for the CLI. |

## Run locally

With Swift 6.2 or newer, run the launcher from the repository root.

```sh
Verification/run
```

The launcher builds both executables with SwiftPM. Relative replay paths passed to the launcher are resolved from `Verification/`. The runner replays the checked-in and local corpus, then explores fresh inputs for each operation. Each edge has its own ID, including parallel edges with identical endpoints. Each graph has up to seven vertices. Sparse cases have up to 14 edges, and selected families also see dense simple graphs. Isolates, loops, capacities, costs, contraction orders and query endpoints are generated. Signed shortest-path inputs include both unrestricted weights for cycle detection and potential-adjusted weights for testing finite distances.

```sh
Verification/run --list
Verification/run --only path --only paths --only distance --only search --only traversal --examples 500 --seed 42
Verification/run --replay results
Verification/run --replay Corpus
```

A replay accepts a directory, one version-1 JSON file, or `-` for standard input. Existing corpus files work directly. A seed reproduces the Swift generator’s stream for each operation even when using `--only`. Historical Hypothesis seeds select a different stream in Swift. The saved graph reproduces the original query with either generator. Swift hash iteration is deterministic within each probe process.

The runner sends one graph at a time to an isolated worker using newline-delimited JSON. Each request creates a fresh graph. A three-second timeout or a stopped worker yields a process finding and the next query starts a new worker. The original one-shot `GraphProbe FAMILY/STRATEGY` interface is also available. Use `--probe PATH` to check a different build that supports the streaming protocol.

## Adding cases and plugins

**Add a concrete regression** by placing a version-1 JSON record in `Corpus/`. The filename is yours to choose. The checker derives the expected answer each time it runs. The following input checks that a cheaper parallel edge is used.

```json
{
  "version": 1,
  "operation": "path/dijkstra",
  "input": {
    "count": 2, "order": [0, 1], "source": 0, "target": 1, "parameter": 0,
    "edges": [
      { "source": 0, "target": 1, "weight": 9, "capacity": 1 },
      { "source": 0, "target": 1, "weight": 1, "capacity": 1 }
    ]
  }
}
```

For local cases, pass `--cases FILE|DIR` during discovery. You can repeat the option. For example, `Verification/run --only path/dijkstra --cases ./MyCases --examples 50 --seed 42` runs the permanent and additional cases before generating 50 more. Use `--replay ./MyCases` to run just that collection. Relative paths start at `Verification/`.

**Vary the inputs for an existing algorithm** by registering a named scenario. This example gives Dijkstra zero-cost edges while reusing its worker, independent path checker, shrinking, and failure presentation.

```swift
let dijkstra = GraphOperation.named("path/dijkstra")!
let zeroCosts = dijkstra.scenario(id: "path/dijkstra-zero-cost") { rng in
    var graph = rng.graph(dijkstra.profile)
    for edge in graph.edges.indices { graph.edges[edge].weight = 0 }
    return graph
}
```

Pass `graphScenarios(custom: [zeroCosts])` to the CLI registry and run `Verification/run --only path/dijkstra-zero-cost`. Give a distribution its own stable ID to keep its seed stream and replay records independently addressable. Graph profiles specify the query, layout, weights, and heuristic. [Scenario registration](Sources/GraphVerification/GraphScenarios.swift) · [Built-in profiles](Sources/VerificationModel/GraphOperation.swift)

**Add an algorithm** by pairing a worker operation with a scenario. For a graph algorithm that returns an existing result shape, declare it with the matching family and input profile in the shared catalog. Implement its call in the corresponding probe file, or supply a `WorkerOperation(id, setup:run:)` to `graphWorkers(custom:)` when it needs different setup. For a new output shape, supply an independent closure to `operation.scenario(check:)` and pass the result to `graphScenarios(custom:)`. Each registry accepts additions and explicit replacements by ID. The setup closure receives the decoded input for each request. The scenario's checker receives the original input and the worker's JSON output. [Graph worker registration](Sources/GraphProbe/GraphWorker.swift) · [Independent path checks](Sources/GraphVerification/PathContracts.swift)

**Use a different input type** by registering a `VerificationScenario` for any `Codable` type. Supply `generate` and `check`, then opt into validation, a reducer, peer comparisons, or custom report details as needed. Register a `WorkerOperation` with the matching ID or set `workerOperation:` explicitly. Plugins are Swift declarations composed when the verification package builds. The engine tests contain a runnable example with a word-list fixture and an unrelated numeric scenario in the same run. [Scenario and replay example](Tests/VerificationEngineTests/PluginTests.swift) · [Worker setup example](Tests/VerificationEngineTests/WorkerTests.swift)

## Reading a failure

Open `Verification/results/summary.md` after a discovery run. Each finding includes the reduced graph in insertion order, the query, expected and actual values, and the first violated check. Edge IDs distinguish parallel edges. A path discrepancy can include one independently verified optimal route. A coloring discrepancy identifies the conflicting edge and the colors assigned to its endpoints. When several outputs would be correct, the expected value describes the requirement or the set of valid choices.

Each finding has a shell command that embeds the entire reduced input. Paste it at the repository root to reproduce that case with `Verification/run --replay -`. The command runs without the search seed or the original corpus file. Replay-only runs write a fresh `results/replay/summary.md`. Both modes also write `report/findings.json` beneath their report directory, with full Swift output, structured comparisons, input, tool versions, library revision and source locations. Use `--report-dir PATH` to choose another destination. Both reports use the current probe and checker on every replay.

After a semantic failure the runner tests order-preserving deletions against Swift. It keeps the failing contract and, for pair-specific checks, the same original vertex pair. Remaining vertices and edges are renumbered. Query sources, goals, per-vertex heuristic estimates and grid locations follow their vertices. Grid cells keep their coordinates, and relative vertex ranks are preserved. For inputs with at most nine vertices and edges combined it checks candidates in increasing vertex count, then edge count, until it finds the smallest valid reproducer within those deletions. Larger inputs use single deletions up to a budget of 128 additional probes. The report states the reduction actually established. Edge weights, capacities and other parameters are held fixed during this pass. Process failures retain the original input.

For operations with compatible strategies, the reporter runs up to two alternatives on the reduced graph and checks each against its own contract. A hierarchy discrepancy uses the specific failing pair for the point-to-point comparison. The JSON includes each alternative’s observed output on success or the discrepancy on failure. A Swift source pointer identifies code to inspect for a recognized symptom.

## Contracts

| Operations | Reference or witness check |
|---|---|
| BFS and DFS search and eager traversal | Ordered adjacency-list BFS levels and visits, DFS discovery and finish order, and examined edge IDs including parallel edges, loops and non-tree edges. Filtered searches report a permitted original-edge path and its depth. DFS depth is measured in its discovery tree. |
| Iterative deepening, bounded and multi-source reachability | First visits by minimum hop depth, depth cutoffs, union of independently bounded reachable sets, minimum distance from any start, duplicate and empty source lists |
| Best-first, Dijkstra, uniform-cost and A* search | Best-first chooses the lowest-ranked available vertex. Weighted searches check every settled vertex, reconstructed path and distance against an independent distance table. Priorities are nondecreasing for Dijkstra, uniform-cost search and A* with a consistent heuristic. Equal priorities can appear in either order. |
| Point-to-point, predicate goals and weighted grids | Cheapest original-edge route to the destination or any matching goal. A* runs with zero, consistent and admissible but inconsistent heuristics. Filtered orthogonal `GridGraph` cases exercise walls, one-way passages and weighted movement with Dijkstra and Manhattan A*. |
| Distances, all pairs, contraction hierarchies and orbits | Hop, weighted and filtered endpoint distances, matrix, CSR and COO storage, reversed and undirected views, reachable negative cycles, saved Bellman–Ford and SPFA paths queried from every possible source, all-pairs distance and path reconstruction, successor iteration and cycle bounds |
| All paths, all shortest paths and k shortest paths | Independent enumeration of vertex-simple routes by original edge ID. Valid ties are interchangeable at the k-th cost boundary. Same-endpoint behavior follows the public operation. |
| Components, graph properties and topological order | Weak and strong partitions, caller-owned component labels, weak components and bipartiteness on both directed graphs and undirected views, cycles, tree and connectivity decisions, topological order as a permutation satisfying every arc |
| Articulation points, bridges, spanning forests and global cut | Cut vertices and original bridge IDs, component-spanning acyclic forest of minimum weight, enumeration of all nontrivial cuts and their crossing edges |
| Maximum flow, minimum-cost flow and matching | Per-edge capacity, net flow conservation, max-flow/min-cut equality, minimum cost at the deliverable demand or maximum flow, feasibility and a legal maximum-cardinality matching |
| Eulerian and Hamiltonian paths and cycles | Existence including disconnected cases, edge or vertex coverage, closure and exact witness incidence |
| Coloring, cliques, vertex ordering and community detection | Proper coloring, maximal clique enumeration, ordering permutations, minimum-degree removal order, reverse Cuthill–McKee breadth levels and neighbor ordering, community partition and its reported modularity |
| Centrality | Out-degree, outward closeness, shortest-path fractions for betweenness, PageRank normalization and its fixed-point equation |
| Isomorphism, planarity and drawing | Bijection preserving directed multiplicities, independent planarity decision, rotation-system validation, Kuratowski subdivision, vertex/edge intersection tests |
| Random graph generation | Seeded model-specific checks on vertex counts, legal endpoints, density extremes, attachment counts and ring rewiring |

Informed search cases store the heuristic table in the replay record. The generator uses distances to the goal to bound the estimates and also generates competing routes that can require reopening an expanded vertex. The verifier checks the returned route against an independent source-to-destination calculation. Multiple-goal queries accept any goal tied for the cheapest reachable cost. Grid queries store the grid width, cell IDs and permitted directed passages, so failures replay with the same geometry.

These are bounded checks of the listed operations. Exact algorithms must attain the optimum. Heuristics are checked against the guarantees they actually make. Each family can extend its generators and reference checks independently.

## Continuous discovery

[Algorithm verification](../.github/workflows/verification.yml) replays and runs a fixed seed on pull requests and pushes to main. Nightly and manual runs draw a fresh seed and a larger budget. GitHub runs scheduled workflows from the default branch.

Discovery first tries simpler weights, capacities, parameters and ranks while preserving the failure. It then applies the graph reductions described above. The saved JSON includes the operation, reduced graph, seed, observed output and violated contract. A crashed or timed-out probe is isolated from other families and its concrete input is saved. The job fails on either a new finding or a previously saved case that still fails. During discovery, new violated contracts are reported throughout the budget. The last quarter also revisits a known failing contract so a different graph can expose the same symptom.

Local discoveries go in `results/`. CI caches the replayable case files and uploads the current report and both corpora as the `graph-verification` artifact even when verification finds failures. The Actions job summary includes the examples and per-operation outcomes. If the report exceeds the job summary size budget, the summary points to the full artifact. A reviewed case can be copied into `Corpus/` for permanent replay independent of cache or artifact retention. Passing corpus cases remain regression tests after a fix.

Run the verifier’s tests with `swift test --package-path Verification` from the repository root. The regular library suite still runs with `swift test` and `swift test --enable-all-traits`.
