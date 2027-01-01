# Unified graph verification

Start with the quick profile from the repository root using Swift 6.2 or newer.

```sh
Verification/run --profile quick
```

This runs the all-traits property tests and, when present, the isolated Swift verifier. Use `swift test` for the ordinary library suite. The launcher selects verification checks, so a successful quick run covers only part of the full test suite.

For protocol requirements, conditional conformances and strategy dispatch,
see the [capability review](CapabilityReview.md) and its public client tests.

## 32-bit WebAssembly checks

The [Platforms workflow](../.github/workflows/platforms.yml) builds the Full library
and runs a [client](Wasm/Sources/main.swift) with 32-bit integers. A graph with 50,000
vertices needs only one edge to overflow a key computed as `source * vertexCount + destination`.
The client checks both outgoing rows and a listed graph with a nonplanar component.

The client also compares the fewest hops with the cheapest route using 0–1 BFS
and Dial’s algorithm. A pipe with a negative unit cost exercises the queue in
minimum-cost flow.

WebAssembly remains unsupported. With the Swift 6.3.3 Wasm SDK and Swift Collections
1.7.8, the linker warns about a signature mismatch for `_swift_stdlib_immortalize`.
Graph queues allocate their first slot directly on wasm32 to avoid that call when
creating an empty deque. Searches that retain visit snapshots can still trap when
creating an empty `TreeDictionary`. This includes breadth-first visits and ordered
depth-first search. Record the SDK and the version in `Package.resolved` when
investigating a trap.

Use a Swift toolchain with WasmKit and a matching WebAssembly SDK.
Choose the identifier from `swift sdk list`, for example

```sh
swift run --package-path Verification/Wasm --disable-index-store --swift-sdk swift-6.3.3-RELEASE_wasm
```

## Deterministic work bounds

Run `swift test --filter OperationCount` for the [operation probes](../Tests/GraphsTests/Complexity).
Swift Testing reports the family and size for each failure. Replay the same pair or walk
down to size one, then remove edges and isolates while the same bound still fails.
Keep both the smallest witness and the growing family. No random seed is needed.

- **Contracts.** Unweighted distance stops at discovery. Multi-source BFS expands each reached vertex once.
  A saved multi-source search consumes its input once. Distance rows run on demand.
  Settled queries share progress, and a memoized hit skips even predecessor lookup.
  See [UnweightedDistances](../Sources/Graphs/AlgorithmImplementations/Traversal/UnweightedDistances.swift)
  and [Reusing results](../Sources/Graphs/Graphs.docc/Concepts/ReusingResults.md).
- **Regression budgets.** For the default traversals we check one row per reached vertex and one
  destination lookup per reached incidence. BFS needs at most one map read per root entry
  and edge. Eager Dijkstra writes at most once per improvement plus the source, then reads
  at most once per edge and queued entry, including stale entries. Revisit these ceilings
  when changing strategies. Observed DFS can batch examinations and bounded DFS can reopen vertices.
- **Chained filters.** The [operation tests](../Tests/GraphsTests/Complexity/FilteredOperationCountTests.swift)
  bound vertex predicate calls per candidate in a chain of filters over one base graph.
  Each rule can check both endpoints. Opening a row can also check its origin, and
  lookup can check both requested endpoints before opening a row. These are regression
  budgets for the built-in views.
- **Saving all predecessors.** On an inline graph with a finite label for every
  listed vertex, finalizing a saved row needs at most one hash per listed vertex
  plus one for the source. The [row probes](../Tests/GraphsTests/Complexity/RowReplayOperationCountTests.swift)
  isolate that work from the search. An unlisted source can make the label count
  match the vertex count even with an unreachable vertex, so check membership too.
  On a directionally filtered undirected graph, a unique predecessor already
  supplies its incoming row. Only ties need the original incoming order.
  When listing order agrees with traversal, the result reuses the saved rows
  without storing a second list of incidences.
- **Incremental planners.** When a distance changes, D* Lite and LPA* can
  reconsider each affected neighbor once even when several edges connect it.
  On three interleaved groups of k parallel edges, the first distance query
  needs at most 3k cost calls. Closing the cheapest edge in one group needs at
  most k − 1 calls. Restoring it takes at most k calls. In a directed clique of
  n vertices with unit integer costs, each direct route wins over any detour.
  Even when an isolated endpoint forces the planner to exhaust the clique,
  n − 1 cost calls suffice. Reading the incidences still takes quadratic work.
  Run `swift test --enable-all-traits --filter PlannerOperationCount`.
- **Contraction hierarchies.** On a directed cycle of n ≥ 3 vertices, each contraction
  needs one shortcut until just two vertices remain. With a supplied order, preparation
  needs at most n − 2 distance additions. Automatic ordering adds n initial scores.
  Run `swift test --filter HierarchyOperationCount` to catch repeated shortcut calculations.
  The [routing benchmarks](../Benchmarks/GraphsBenchmarks/Routing.swift) time preparation,
  restoration and repeated path queries separately.
- **DAG propagation.** With the order already supplied, a caller-owned map needs one
  order pass, one read per vertex and one read and write per edge. Returning a dictionary
  adds a seed pass. Path counts and shortest distances visit the entire order but only
  open outgoing rows for reachable vertices. For a single-pass source, building a
  longest-path subgraph and counting its paths together open each reachable row
  once and evaluate each outgoing edge cost once. A chain of k diamonds has
  2ᵏ tied paths with unit costs. Run `swift test --filter DAGOperationCount`
  to check the counts on chains, stars, parallel edges, diamonds and disconnected graphs.

The probes measure calls across the graph, sequence, property map and cost interfaces.
They cannot detect expensive work inside an individual call, heap operations or storage copies.
Use the [benchmarks](../Benchmarks/README.md) to investigate those costs.

### Reading a failed count

Count row requests separately from iterator pulls. A provider can compute an entire row on request.
The final pull that returns `nil` also counts, so draining a row of length n takes n + 1 pulls.
The following budgets describe the current strategies and can change with their implementations.

| Probe | Small input | Expected work |
|---|---|---|
| Union-find | One filtered isolate | List vertices once and reuse registration order. |
| Strong components | A chain and a disconnected island | Tarjan can close the first component before reading the next root. Kosaraju scans each row once in each direction. |
| Kahn | One diamond | Read each outgoing row once. After counting incoming incidences, report release events only for the requested batches. |
| [Product counts](../Tests/GraphsPublicInterfaceTests/ProductReadTests.swift) | One loop and an isolate in each factor | Compare counts with enumeration for both loop orientations or just one. Cancel at each getter with either factor opted in. No later getter should run. |
| Tensor and strong products | An empty row or a row with only removed edges | Tensor iteration opens the right row only after a usable left move. A complete right scan without a neighbor ends the simultaneous moves. The strong product still emits its Cartesian incidences. |
| Undirected view | One arc | A prefix satisfied by outgoing edges needs no incoming provider. Switch providers at most once. |
| Filtered or induced view | A hidden vertex with a loop | Request neither base row for that vertex. |
| A* | An isolated source | At most one heuristic and priority evaluation per enqueue. A cheaper offer can reopen a vertex. |
| Weighted point queries | Source equals goal, with a loop | Unobserved Dijkstra, uniform-cost, A*, Dial and 0–1 BFS skip the goal row. Observers still see a complete visit. |

Keep the query shape fixed when shrinking. A resumable search needs the frontier for later queries,
and recording all predecessors can require scanning the whole optimal level for zero-cost ties.

## Choose a runner

| What do you want to check? | Command | What it does |
|---|---|---|
| A graph or algorithm contract during development | `Verification/run --runner properties --profile quick` | Swift Testing and PropertyBased generate typed inputs, shrink failures and check small graphs exhaustively. |
| [A strategy that might hang or crash](README.md#how-a-query-travels-through-the-verifier) | `Verification/run --runner verifier --profile ci` | The verifier chooses new combinations of graph features and sends generated and saved queries to isolated Swift workers. |
| [Agreement with an independent library](README.md#client-configurations-and-independent-answers) | `Verification/run --runner atlas` | Python and NetworkX compare a fixed catalog of graph topologies with results from the Swift worker. |
| Code paths that generated graphs rarely exercise | `Verification/run --runner fuzz FuzzAlgorithms 60` | libFuzzer mutates bytes under AddressSanitizer and keeps inputs that reach new code. |
| Parser failures or lost graph structure | `Verification/run --runner fuzz FuzzReaders 60` | Exercises JSON, DOT and GraphML readers and checks round trips, including endpoint identity and multiplicity. |

[The launcher](run) and [property tests](../PropertyTesting/README.md) live in [#21](https://github.com/tevelee/swift-graphs/pull/21). [#22](https://github.com/tevelee/swift-graphs/pull/22) adds the verifier and Atlas driver, documented in `Verification/README.md`. [#23](https://github.com/tevelee/swift-graphs/pull/23) adds the two targets described in `Fuzzing/README.md`. Each standalone package can run without the other.

## What the runners share

[GraphChecks](../Tests/GraphChecks/README.md) describes the input, computes expected answers from the original edges and validates results. It depends only on the Swift standard library. The [root manifest](../Package@swift-6.2.swift) compiles these sources only when `GRAPHS_PROPERTY_TESTS=1`. The launcher sets this for the property test command. The standalone tools import the same sources through a [local package](../Tests/GraphChecks/Package.swift). Library clients still depend only on the `Graphs` product.

```mermaid
flowchart TD
    P[PropertyBased generators] --> G[GraphSpec and query]
    V[Verifier scenarios and saved cases] --> G
    F[FuzzAlgorithms byte decoder] --> G
    G --> R[Independent reference calculation]
    G --> A[Public Graphs API]
    A --> I[Map descriptors back to input IDs]
    R --> C[Shared result checks]
    I --> C
    C --> O[Runner reports or reduces the failure]
```

The diagram follows an algorithm query. Runners select the checks that apply to each operation. The Atlas comparison computes its expected answers in NetworkX. [Reader fuzzing](../Fuzzing/README.md#fuzzreaders) keeps raw bytes so that malformed input can reach the parser. Event streams, storage edits and other specialized contracts stay with the runner that understands them.

### A shortest path with parallel edges

The first [shared example](../Tests/GraphChecks/Sources/GraphChecks/PathExample.swift) asks for a path from vertex 0 to vertex 2. Vertex 3 is isolated.

| Edge ID | Source | Destination | Weight |
|---|---:|---:|---:|
| 0 | 0 | 1 | 9 |
| 1 | 0 | 1 | 1 |
| 2 | 1 | 2 | 1 |

Both edge sequences `[0, 2]` and `[1, 2]` visit vertices `[0, 1, 2]`. Their costs are 10 and 2. Comparing only the vertices would miss a wrong choice of parallel edge.

[The path checker](../Tests/GraphChecks/Sources/GraphChecks/ShortestPaths.swift) verifies reachability, declared endpoints, vertex order and each original edge ID. It sums the actual edge weights and accepts any route that attains the independent optimum. [Checker tests](../Tests/GraphsPropertyTests/GraphChecksTests.swift) cover ties, unknown IDs, broken walks and unreachable destinations.

Swift Testing runs this query alongside generated examples. The verifier expands the shared cases for each strategy listed in its shortest-path suite. The [algorithm fuzzer](../Fuzzing/README.md#fuzzalgorithms) runs them before mutation. Adding a suitable query to `PathExample.regressions` gives all three runners the same concrete regression.

## Profiles and prerequisites

| Profile | Standard property iterations | Generated inputs per verifier scenario | Verifier seed | Seconds per fuzz target with `--runner all` |
|---|---:|---:|---|---:|
| `quick` (default) | 8 | 8 | 42 | 5 |
| `ci` | 100 | 50 | 72601 | 15 |
| `nightly` | 2,000 | 500 | Fresh each run | 300 |

`PROPERTY_ITERATIONS` overrides the standard property budget. [Certificate checks](../Tests/GraphsPropertyTests/CertificateProperties.swift) use one fifth of that budget with a minimum of 20. The nightly profile also raises the bounds for exhaustive checks. The verifier replays fixed cases in addition to its generated budget. Its seed controls only verifier generation.

```sh
Verification/run --profile ci --only shortest-paths
Verification/run --runner all --profile quick
```

Use `--only shortest-paths` with a common profile to focus the two Swift runners. Other selectors such as `--only path/dijkstra` and flags such as `--replay` go directly to the verifier. Put `--runner` first when selecting one tool.

`--runner all` runs the available tools in order and stops at the first failure. It reports absent packages. Selecting a missing runner explicitly fails. When both packages are present, install NetworkX 3.6.1 in a Python 3.11+ environment and set `PYTHON` to that interpreter. For fuzzing, use the official Swift 6.3 Linux image or set `SWIFT` to a swift.org compiler with libFuzzer. Ordinary property and verifier runs need neither Python nor the sanitizer runtime.

To compare with NetworkX locally, use an interpreter that has the pinned version installed. The [Atlas driver](https://github.com/tevelee/swift-graphs/pull/22) accepts a single topology index for focused checks.

```sh
python3 -m venv Verification/.venv
Verification/.venv/bin/python -m pip install 'networkx==3.6.1'
PYTHON=Verification/.venv/bin/python Verification/run --runner atlas --index 42
```

## Reproduce a failure

| Source | Save | How to replay |
|---|---|---|
| Swift property | Test name, printed seed and reduced input | Use the [printed command](../PropertyTesting/README.md#reproduce-a-failure) with `PROPERTY_SEED` and the same traits. |
| Isolated verifier | Reduced JSON, or the original input after a crash or timeout | Run `Verification/run --replay Suites/shortest-paths.json` for a checked-in example. Relative paths start in `Verification/`. |
| NetworkX | Atlas index, operation and JSON request | Run `Verification/run --runner atlas --index 42` with the reported index. |
| [libFuzzer](../Fuzzing/README.md#replay-a-failure) | Exact artifact bytes and target name | Run `Verification/run --runner fuzz FuzzReaders --replay Fuzzing/Corpus/Readers/combining-mark`. File paths start in the caller's working directory. |

Keep a small permanent regression once the defect is understood. A concrete query survives changes to the generator. Keep worker-specific records in `Verification/Corpus/` and parser bytes in `Fuzzing/Corpus/Readers/`. Use the [guide to adding a check](../Tests/GraphChecks/README.md#adding-a-check) when the same rule applies across runners.

## Continuous integration

The workflows run separately so each job installs only its own dependencies. [Regular CI](../.github/workflows/ci.yml) runs the property target on supported toolchains. [Graph properties](../.github/workflows/properties.yml) also tests the minimal package and each independent SwiftPM trait. Scheduled and manual runs include the larger property campaign.

The algorithm workflow runs the verifier and Atlas comparison on relevant changes. The fuzz workflow runs short campaigns on changes to the harness, launcher, shared checks or workflow. Both schedule longer runs and retain failure artifacts. A local `ci` profile selects input budgets. GitHub Actions also runs the build matrix, tool tests and artifact handling.
