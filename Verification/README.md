# Generated algorithm verification

See [Unified graph verification](Overview.md) to choose between Swift properties, isolated workers, NetworkX and coverage-guided fuzzing. Use the isolated verifier when you want to explore rare graph shapes, preserve a crash or replay a specific counterexample.

## Algorithm completions

[All-pairs calls](Tests/GraphCompilationTests/StrategyDiagnosticTests.swift)
distinguish a table algorithm passed to `using:` from a single-source strategy
passed to `repeating:`. The positive and negative examples use the same search.

[Component queries](Tests/GraphCompletionTests/ComponentCompletionTests.swift) check that
the graph offers only the component operations supported by its capabilities and enabled traits.
The [dispatch tests](../Tests/GraphsPublicInterfaceTests/ComponentDispatchTests.swift)
exercise both default strong-component orders and check that each operation reads the graph independently.

Run `Verification/check-algorithm-completions` from the repository root. CI uses Swift 6.3 on Linux. The command builds Core, default and Full clients plus clients enabling only Tours, Cliques or Isomorphism in turn. Each run checks both the suggestions at a call site and the calls that should compile there. Full also checks the complete suggestion lists and [text snapshots](Tests/GraphSnapshotTests/).

The command sets `GRAPHS_COMPLETION_TESTS=only` to skip the verifier executables. To run just the default client checks, use `GRAPHS_COMPLETION_TESTS=only GRAPHS_COMPLETION_PROFILE=default swift test --package-path Verification`. To include the verifier tests with Full, use `GRAPHS_COMPLETION_TESTS=1 swift test --package-path Verification`. The root package and ordinary verification runs omit [CompletionTesting](https://github.com/tevelee/swift-completion-testing), [CompilationTesting](https://github.com/pointfreeco/swift-compilation-testing) and [SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing).

The [algorithm tests](Tests/GraphCompletionTests/AlgorithmCompletionTests.swift) place `1️⃣` after the dot in a client’s `using:` argument. Each snapshot lists the full signatures of the static methods SourceKit suggests, including overloads. Comments identify the declaring protocols when different scopes offer the same name and argument labels. For example, `dijkstra` belongs in the shortest path list and must stay out of the minimum spanning tree list.

The [member tests](Tests/GraphCompletionTests/GraphMemberCompletionTests.swift) compare what appears at `graph.1️⃣` for a generic `G: Graph` and a concrete `WeightedGraph<Int, UInt>`. They also cover multi-source search, bipartite matching, weights, grid heuristics, traversal and search results. Member snapshots include declarations from Graphs so additions to the Swift standard library do not change the expected lists.

[TraitCompletionTests](Tests/GraphCompletionTests/TraitCompletionTests.swift) checks the generic helpers described in [Graph Concepts](../Sources/Graphs/Graphs.docc/Concepts/GraphConcepts.md#focus-code-completion-in-a-helper). Start with an incidence graph and hashable vertices, then add a vertex list, an edge list and hashable edges. Check the first point where each operation should appear. The [compilation benchmark](../Benchmarks/Compilation/Queries.swift) exercises the same constraints with real calls.

Check both suggestions and compilation. For example, `search(fromAnyOf:using:)` should offer only strategies that seed a shared frontier. SourceKit can still suggest a factory whose weight requirements the graph does not meet. [The public API check](check-public-api) compiles A* with one source and checks that the compiler rejects it with several.

[SearchFactoryTests](Tests/GraphCompilationTests/SearchFactoryTests.swift) uses the same client twice. First it asks SourceKit which factories appear after the dot. Then it compiles each supported example in isolation, including the stored-weight and explicit-weight forms. When adding a factory, supply its name with labels and a call with concrete arguments. The empty `diagnostics` string requires a clean compile.

[ActorTransferTests](Tests/GraphCompilationTests/ActorTransferTests.swift) compiles Swift 6 clients through SIL generation. A type check alone can miss unsafe transfers between actors. Pair a legal one-way transfer with a client that reads an alias after the call. Check that the compiler points to the transfer and identifies the alias when it can.

[DiagnosticTests](Tests/GraphCompilationTests/DiagnosticTests.swift) checks where the compiler places each error, what it says and whether it emits extra diagnostics. Use the same Swift version as CI when reviewing a change. Keep checks that need only part of a message in `check-public-api` for the wider compiler matrix. The [property macros](../Macros/README.md) have a separate diagnostic suite.

Full also checks parallel edges in DOT and GraphML, breadth-first events on a cycle and the Markdown report for a failed replay. The report snapshot replaces the line containing the revision, toolchain and timestamp. All snapshots run with recording disabled. Review the diff before editing the expected text.

## Run locally

Run these commands from the repository root with Swift 6.2 or newer. The first runs only the verifier. The second runs the shared shortest-path regressions without generating inputs.

```sh
Verification/run --runner verifier --profile ci
Verification/run --replay Suites/shortest-paths.json
```

The [launcher](run) delegates verifier arguments to [verify](verify), which builds `GraphVerifier` and `GraphProbe` with SwiftPM. The [package](Package.swift) uses the local Graphs library with the Full trait, GraphChecks and Swift Algorithms. Python is needed only for the [NetworkX comparison](#client-configurations-and-independent-answers).

## How a query travels through the verifier

A **scenario** registers a stable replay ID, an input type, a generator and a correctness check. Its **worker operation** calls a public Graphs API on a fresh fixture. Several scenarios can send different kinds of inputs to the same worker operation.

| Component | Responsibility |
|---|---|
| [GraphVerifier](Sources/GraphVerifier/main.swift) | Select the profile and scenarios and locate the probe, saved cases and reports. |
| [VerificationEngine](Sources/VerificationEngine) | Choose inputs, isolate workers, handle process failures, reduce semantic failures and write reports. The engine is independent of graph types. |
| [VerificationModel](Sources/VerificationModel/Model.swift) | Encode the input and result as JSON. Keep query endpoints, heuristics and order alongside the graph. Use the shared `Arc` and `Route` types. |
| [GraphProbe](Sources/GraphProbe) | Build a new graph, call the requested strategy and translate descriptors back to the original input IDs. |
| [GraphVerification](Sources/GraphVerification) | Generate graph-specific cases, select a check for each operation and preserve the failing rule during reduction. |
| [GraphChecks](../Tests/GraphChecks/README.md) | Compute reference answers over the original arcs and check returned results independently of Graphs. |

For the [parallel-edge example](Overview.md#a-shortest-path-with-parallel-edges), [GraphSuite](Sources/GraphVerification/GraphSuite.swift) expands the shared query for both strategies in [shortest-paths.json](Suites/shortest-paths.json). The worker returns a route. [Reference.swift](Sources/GraphVerification/Reference.swift) computes the optimum through `Input.graph`. [PathContracts.swift](Sources/GraphVerification/PathContracts.swift) calls the shared validator and attaches the original vertex pair, route and any offending edge ID to a failure. The reducer can then preserve the same rule and query while deleting unrelated edges.

A crash or timeout leaves the original request available for replay. The next request can start a new worker. A disagreement with NetworkX takes a separate path through [atlas.py](atlas.py), which prints the failing request and Atlas index.

## Generated inputs

A normal campaign replays the checked-in suites, corpus and local discoveries in `results/` before generating fresh inputs. Parallel edges keep distinct IDs. The default graph generator draws up to seven vertices. Guided mutations can add an eighth vertex. Authored suites can specify up to eight. Fresh sparse cases have up to 14 edges. Selected families also see dense simple graphs. The generator varies isolates, loops, capacities, costs, contraction orders and query endpoints. Signed shortest-path inputs include unrestricted weights for cycle detection and potential-adjusted weights for testing finite distances.

```sh
Verification/run --list
Verification/run --only path --only paths --only distance --only search --only traversal --examples 500 --seed 42
Verification/run --only relations --only products --examples 500 --candidates 8 --seed 731
Verification/run --replay results
Verification/run --replay Corpus
```

### Selecting cases and configuring a run

Use `Verification/run --list` to find scenario IDs. Use `--list-cases` to see concrete case names and their source files. A case-name filter is case-insensitive and runs just the matching fixed inputs. Pair it with `--only` to select one family or algorithm.

```sh
Verification/run --list-cases --only traversal
Verification/run --case diamond --only traversal/bfs
Verification/run --profile quick --only path/dijkstra --verbose
Verification/run --profile ci --examples 100 --seed 42
```

The checked-in [profiles](Profiles) control run settings. `quick` runs eight inputs per scenario with seed 42, `ci` runs 50 with seed 72601, and `nightly` runs 500 with a fresh seed. Both CI profiles choose among eight candidates per generated input. A custom file can contain any of the following fields.

```json
{
  "only": ["path/dijkstra", "search"],
  "examples": 100,
  "candidates": 8,
  "seed": 42,
  "cases": ["MyCases"],
  "timeoutMilliseconds": 5000,
  "verbosity": "normal"
}
```

Load it with `Verification/run --profile MyProfile.json`. CLI values override profile values regardless of argument order. Repeated `--only` flags replace the profile selection. Repeated `--cases` flags add to its case paths. All relative paths use the launcher’s working directory, `Verification/`. Use `--quiet` for findings and totals or `--verbose` to see each evaluated input, its worker output and its outcome. `Verification/run --runner verifier --help` lists all worker options.

A replay accepts a directory of JSON files, a suite, a version-1 replay record, a generated `report/findings.json`, or `-` for standard input. It runs only the concrete examples in those inputs. Use the same seed and candidate count to reproduce each scenario’s generated inputs even when using `--only`. Historical Hypothesis seeds select a different stream in Swift. The saved graph reproduces the original query with either generator. Swift hash iteration is deterministic within each probe process.

The runner sends one graph at a time to an isolated worker using newline-delimited JSON. Each request creates a fresh graph. A timeout (three seconds by default, configurable with `--timeout-ms`) or a stopped worker yields a process finding and the next query starts a new worker. The original one-shot `GraphProbe FAMILY/STRATEGY` interface is also available. Use `--probe PATH` to check a different build that supports the streaming protocol.

## Finding new combinations

For measured comparisons with Swift property testing, NetworkX and the Graph Atlas, see the [testing tools evaluation](testing-tools.md).

`--examples` sets the number of inputs checked per scenario. `--candidates` controls how many proposals the generator considers before choosing each input. A value of 1 keeps the original random stream. Values up to 16 trade more generation time for a chance to exercise new combinations within the same worker budget.

```sh
Verification/run --only path --only search --examples 50 --candidates 8 --seed 72601
Verification/run --replay results/report/findings.json --case 'tied minimum cost' --verbose
Verification/run --only edits --only gridNeighborhood --only families --profile ci
```

Each scenario labels inputs with properties such as a cheaper detour, an inconsistent heuristic or a later parallel edge with lower cost. The engine scores a candidate by counting new labels and new unordered pairs of labels within that scenario. When scores tie, a previously unseen set of labels wins. Remaining ties favor the first proposal. A separate seeded stream supplies the extra proposals. The engine counts only executed inputs and starts a fresh coverage table for each run. Pair counts measure combinations of the declared input features. They provide no estimate of source coverage or the probability of finding a defect.

For eligible path and search multigraphs, the generator also mutates earlier inputs that introduced a new set of labels. It can remove, duplicate, reverse, reorder or subdivide an edge, or set its weight to zero. A* estimates are adjusted for the edited graph and validated again. Custom generation recipes keep their own constraints. Plugins can supply `Discovery(classify:mutate:)` on a scenario, with a finite set of descriptive labels and an optional mutation function. [Selection](Sources/VerificationEngine/Discovery.swift) · [Graph features and mutations](Sources/GraphVerification/Discovery.swift)

The Markdown report lists observed feature frequencies and pair counts per scenario. In the JSON report, `discoveries` holds the first concrete input for every nonempty label set per scenario, including passing examples. Replay the file with `--case` to filter by a feature name or `--only` to select an algorithm. The report also includes minimized failures. A replay writes its own report in `results/replay/` by default.

Use `--generate-only` to measure discovery independently of saved regressions. This skips fixed inputs while retaining suite generators. For example, compare the current checker with an older compatible worker and replay just the resulting failures against the current build. Use a separate corpus directory to keep the historical findings out of normal runs.

```sh
Verification/run --profile ci --generate-only --probe /path/to/old/GraphProbe --corpus results/history
Verification/run --replay results/history/report/findings.json --case 'finding ·'
```

### Client configurations and independent answers

The [client configuration sweep](Tests/GraphProbeTests/ClientConfigurationTests.swift) runs with `swift test --package-path Verification`. It checks all five sources in 84 configurations of the same graph. The choices are adjacency list, matrix, CSR or COO storage, base, reversed or undirected incidence, complete or defaulted cost maps, edge insertion order and parallel edges. Only the matrix excludes parallel edges. A bounded walk calculation over the transformed arcs supplies the expected distances.

The [NetworkX comparison](atlas.py) exercises the real streaming worker on every [Graph Atlas](https://networkx.org/documentation/stable/reference/generated/networkx.generators.atlas.graph_atlas_g.html) topology through seven vertices. It assigns directions and weights deterministically and adds loops, parallel and reciprocal edges. It compares bridge IDs, cut vertices, minimum spanning forests, global minimum cuts, maximal cliques, planarity decisions and distances from every source. Each topology starts with one directed multigraph. The reference graph uses a distinct key for each stored edge so reciprocal arcs stay distinct in an undirected view.

For connected components, the comparison checks weak connectivity using DFS, union-find and vertex labels. It checks strong connectivity with Tarjan, Kosaraju and a lazy stream. In the single-pass variants each completion event must match a returned component. The stream must finish one component per request without reopening any input sequence.

For every source, the driver checks hop counts, Dial’s algorithm, Dijkstra with adjacency list, CSR, COO and matrix storage, and Dijkstra on reversed and undirected views. Only the matrix input collapses parallel arcs to the cheapest arc in each direction. Its expected distances still come from the full multigraph.

For signed paths, a potential difference changes each arc cost while preserving every cycle’s total cost. NetworkX computes the expected rows with Bellman–Ford. The driver checks every reachable distance and follows each returned path for Bellman–Ford, SPFA, Johnson and Floyd–Warshall. Equal-cost routes may use different edge IDs. For negative-cycle detection, odd Atlas indices also get a negative return trip. A cycle affects only sources that can reach it.

The `distance/bellmanFordRows` and `distance/spfaRows` workers compute all rows from one vertex iterator supplied in reverse order. Bellman–Ford also gets a single-pass edge list. Each worker checks that iteration starts lazily, lists vertices exactly once and publishes complete results in source order. The driver compares distances by vertex ID with the same signed reference matrix.

For Eulerian paths and cycles, NetworkX ignores isolated vertices. The Swift worker gets a fresh single-pass input for each directed and undirected query. The comparison checks the default, BFS and DFS decisions, rejects repeated reads, and follows Hierholzer’s returned edges in order. Each original edge must occur once, even when two edges have the same endpoints. The `euler/split` query keeps one orientation per edge in a filtered view and restores undirected incidence. An edge list can answer symmetry checks while each underlying row is available only once.

For planar embeddings, the driver checks every neighbor list and asks NetworkX to validate the returned cyclic orders. For a nonplanar graph it checks the certificate edges against the input, suppresses degree-two vertices and verifies the named K₅ or K₃,₃ subdivision. Both drawing queries must place vertices at distinct grid points without edge crossings or vertices inside edges.

For maximum flow, the driver selects one ordered pair of distinct vertices per topology with at least two vertices. NetworkX sums capacities of parallel arcs in each direction. The driver checks Dinic, Edmonds–Karp and Ford–Fulkerson against this optimum, then verifies each original arc’s capacity and the net flow at every vertex.

For Prim, Kruskal and Borůvka, NetworkX checks the components, edge count and total weight of the returned forest. Several forests can tie. For Stoer–Wagner, the reference sums the capacities of parallel links and takes the smallest flow-based cut value from vertex 0 to every other vertex. Every partition separates 0 from at least one of them. The comparison also checks the returned partition, its crossing edges and both orientations of every selected link.

```sh
python3 -m venv Verification/.venv
Verification/.venv/bin/python -m pip install 'networkx==3.6.1'
Verification/.venv/bin/python -B Verification/test-atlas
PYTHON=Verification/.venv/bin/python Verification/run --runner atlas
PYTHON=Verification/.venv/bin/python Verification/run --runner atlas --index 42
```

This optional local comparison requires Python 3.11 or newer. CI runs it alongside the Swift verifier, skipping manual runs with a scenario or case filter. A mismatch prints the atlas index, operation, expected and actual output and the exact JSON request. Pass that JSON on standard input to `Verification/.build/debug/GraphProbe OPERATION` or rerun the index with `--probe PATH` to check a different worker. The Swift reducer and its corpus apply to native scenarios only.

### Condensations and quotients

Run `Verification/verify --only condensation --only quotient --examples 1500 --seed 731 --candidates 8` to check the default condensation, explicit Tarjan and Kosaraju strategies, and a caller-supplied partition. The probe lists vertices by their input rank. It supplies each vertex list and each incidence row only once. The direct operation and a reduction using the saved groups get separate copies of that input.

Mutual reachability determines the strong components. The verifier then uses the chosen strategy’s group indices to check the keys and members. The partition scenario instead assigns ranks modulo two to four groups, leaving the last group empty and the corresponding vertices unassigned. Quotients can have cycles.

Component discovery reads every vertex’s outgoing row. When the groups are already known and fewer than two are nonempty, no edge can cross. The verifier then requires zero vertex listings and zero row reads.

The verifier sorts input edges by source rank and original position. It checks which edges cross groups, their order within each group pair, and the incoming and outgoing rows. The reduction must initialize one value per ordered pair and visit each crossing edge once in incidence order. Repeated links keep distinct input IDs.

### Stateful and bounded checks

- `edits` builds histories of 5–24 enabled operations on five reusable vertex labels. The same simple directed graph model applies to the adjacency list, matrix, CSR and COO backends. Each step checks the live edges, vertices, degrees, minimum hops from the lowest live label and the lifetime of graph-owned properties. A failure reports the first affected step and compares the same trace across backends. Reduction drops operations and dependent uses while preserving the failed rule. [State model](Sources/GraphVerification/EditTrace.swift)
- `gridNeighborhood` checks directed edge lookup, incoming and outgoing incidence and degrees against independent coordinate geometry. The test suite also exhausts every subset of eight directions on rectangles with width and height from 0 through 2, at every cell and one cell beyond each boundary. [Grid sweep](Tests/GraphProbeTests/GridNeighborhoodTests.swift)
- `families/incidence` derives neighborhoods and hop distances from the full edge sequence for nine graph families. It compares these to the graph’s adjacency, incidence, lookup, degree and distance APIs. The tests sweep every supported small size and query vertex, with two extra nonmember queries for neighborhood operations. [Family sweep](Tests/GraphProbeTests/FamilyQueryTests.swift)

The design draws on rule-based state machines, exhaustive enumeration of small domains and combinatorial testing. The verifier implements these techniques in Swift to reuse the existing isolated worker, deterministic streams and replay records. [Hypothesis stateful tests](https://hypothesis.readthedocs.io/en/latest/stateful.html) · [SmallCheck](https://doi.org/10.1145/1543134.1411292) · [NIST combinatorial testing](https://csrc.nist.gov/projects/automated-combinatorial-testing-for-software)

Two other tools address related needs. SwiftCheck supplies generators and shrinking for Swift properties. Muter changes Swift source and runs tests to see which changes survive. The verifier’s input mutations exercise the library as built. Historical worker binaries can be checked with `--probe` to measure whether a generator exposes a known defect. [SwiftCheck](https://github.com/typelift/SwiftCheck) · [Muter](https://github.com/muter-mutation-testing/muter)

### Checking matchings

Run `Verification/verify --only matching --examples 1500 --seed 731 --candidates 8` to exercise all four matching scenarios. Hopcroft–Karp is checked against the minimum vertex cover. For blossom and both Hungarian objectives the verifier tracks reachable sets of paired vertices, at most 256 sets for eight vertices. A loop cannot pair a vertex with itself. For each set, every remaining edge is eligible exactly when both endpoints are free.

Hungarian assignments maximize the number of pairs first. Among those assignments the verifier compares the minimum or maximum total cost, using the original edge IDs to distinguish parallel edges. Signed weights from −65,535 through 65,535 keep these sums exact. Different pairings with the same optimal size and cost are valid.

The verifier also traverses the matching as a graph. It checks that isolates remain visible, both orientations retain the selected input edge, and looking up the pair returns the correct incidence. For every parallel alternative it builds a second matching with that edge in the same position. The original matching must reject both orientations of the substitute.

## Writing graph suites

For shared shortest-path cases, use `"regressions": "shortest-paths"` as in [the shortest-path suite](Suites/shortest-paths.json). The loader expands [the same fixed queries](../Tests/GraphChecks/Sources/GraphChecks/PathExample.swift) for each selected path algorithm. They support case filtering, replay and reduction like inline cases. Keep inputs specific to worker failures in `Corpus/`.

Add a JSON file to `Verification/Suites/` to include it in local and CI runs. List the algorithms once, then describe one or more named cases or generators. Each listed algorithm runs every declaration against its own independent correctness check. Use `Verification/run --list` to find algorithm IDs.

```json
{
  "algorithms": ["path/dijkstra", "path/bidirectional"],
  "cases": [
    {
      "name": "The later parallel edge is cheaper",
      "graph": {
        "vertices": ["start", "goal"],
        "from": "start",
        "to": "goal",
        "edges": [
          {"from": "start", "to": "goal", "weight": 9},
          {"from": "start", "to": "goal", "weight": 1}
        ]
      }
    }
  ],
  "generators": [
    {"id": "zero-cost-cycles", "generate": {"topology": "cycle", "vertices": [2, 7], "weights": 0}}
  ]
}
```

Here the checker must accept a route of cost 1 for the fixed graph. The generator explores directed cycles of two through seven vertices, all with zero-cost edges. Each generator gets its own seed stream under `algorithm/id`. Choose a stable ID using letters, digits, hyphens or underscores. Run the checked-in examples from the repository root. [Shortest paths](Suites/shortest-paths.json) · [A* with a cheaper detour](Suites/informed-search.json) · [BFS and DFS on a diamond](Suites/traversal.json) · [Bounded search](Suites/bounded-search.json)

```sh
Verification/run --replay Suites/shortest-paths.json
Verification/run --only path/dijkstra/zero-cost-cycles --examples 100 --seed 42
Verification/run --only traversal --examples 50 --seed 42
```

Use `--cases FILE|DIR` to try a local suite alongside the checked-in suites. Repeat it for multiple paths. For example, `Verification/run --cases MyCases.json --only path/dijkstra --list` lists Dijkstra and its available generators. Selecting an algorithm includes all its generators. Selecting a generator runs that distribution alone. Replay a suite with `--replay` to check only its fixed cases.

### Describing a concrete graph

| Field | Meaning |
|---|---|
| `vertices` | Ordered list of unique names. Include isolated vertices here. |
| `edges` | Directed edges in insertion order. Use `from` and `to` for names and optionally `weight` and `capacity`. Both default to 1. Repeated edges keep distinct IDs. Omitting `edges` gives an edgeless graph. |
| `from`, `to` | Endpoints for a point-to-point query. Single-source searches and traversals take `from`. Whole-graph and all-pairs queries need neither. |
| `sources`, `goals` | Lists for multi-source and multi-goal queries. A multi-goal query also takes `from`. Empty lists and repeated entries are supported. |
| `rankOrder` | All vertex names in order from lowest to highest rank. Defaults to vertex declaration order. |
| `heuristic` | Estimates keyed by vertex name for informed A* operations. Unspecified estimates default to zero. The suite loader checks admissibility and, when required by the operation, consistency. |
| `grid` | Grid width and a row-major cell ID for every named vertex, e.g. `{"width": 2, "cells": {"home": 0, "park": 1}}`. Directed edges specify the permitted moves between orthogonal neighbors and have positive weights. |
| Query limits | Use `k` for Yen, `maxDepth` for bounded or iterative-deepening search, `maxEdgeWeight` for filtered search, or `maxDestinationRank` for filtered hop distance. A fixed case defaults to zero. Query limits are in 0 through 32. The underlying integer `parameter` is available for other operation-specific settings. |

A named graph accepts three edge representations. All use the same `vertices` array, so isolates retain their identity. Choose one per graph.

| Field | Example on vertices `["s","t"]` | Interpretation |
| --- | --- | --- |
| `edges` | `[{"from":"s","to":"t","weight":0}]` | Edge IDs follow array order. |
| `adjacencyList` | `{"s":["t",{"to":"t","weight":0,"capacity":3}]}` | Each entry adds one outgoing edge. Rows follow vertex order, neighbors keep their given order, and omitted rows are empty. Weight and capacity default to 1. |
| `weightMatrix` | `[[null,0],[null,null]]` | Row is source, column is destination. A number is an edge of that weight and capacity 1, including zero on the diagonal. Use `null` for an absent edge. |

### Describing generated inputs

A generator can inherit all the algorithm's defaults with `"generate": {}`, or override individual fields. Use an integer for a fixed value and a two-element array for an inclusive range. For example, `{"topology": "chain", "vertices": 6, "maxDepth": [0, 3]}` checks several depth cutoffs on a six-vertex chain with `search/depthLimited`.

| Field | Choices |
|---|---|
| `topology` | `chain` connects each vertex to the next. `cycle` also connects the last to the first. `dag` draws edges that point forward in a hidden ordering and shuffles both the edge list and vertex ranks. `diamondWithBypass` builds two two-edge routes and a direct edge between the queried endpoints, leaving additional vertices isolated. `disconnected` builds two separate chains. `parallelEdges` adds two arcs from the same start to the same target. `edgeless` leaves every vertex isolated. Omit the field for the algorithm’s usual graph layout, including grids and bipartite graphs. |
| `vertices` | Vertex count. The accepted minimum depends on the query and topology. The maximum is 8. |
| `weights`, `capacities` | Per-edge integer values. The suite format accepts weights from −65,535 through 65,535 and flow capacities from 0 through 65,535. Grid weights start at 1. For a finite-distance algorithm, negative weights can be generated with a chain, a DAG, a diamond with a bypass, separate chains or parallel edges. |
| Query limits | The same names as in a concrete graph. For example, `"k": [1, 4]` varies the number of paths requested from Yen. |

The [topological scheduling suite](Suites/topology.json) runs DFS, FIFO Kahn and priority Kahn on the same examples. Run `Verification/verify --only topology --examples 1500 --seed 731 --candidates 8` to include both unrestricted graphs and the shuffled DAGs. A DAG can have up to two arcs per pair when the storage supports parallel edges.

Each case uses an adjacency list and a graph that supplies each outgoing row once. The verifier derives the earliest batches by removing all unblocked vertices together. Vertices within a batch follow insertion order in the adjacency list and `rankOrder` in the single-pass graph. On the adjacency list, the verifier also reconstructs the result from its public order and cycle witness to check scheduling without a saved generation plan.

For serial Kahn orders the verifier recalculates the ready set after each completion. Priority Kahn favors even vertex IDs, with earlier readiness breaking ties. When a cycle blocks a complete schedule, the verifier checks its closing edge and the runnable prefix that `lazy.topologicalGenerations()` yields on each graph.

A product scenario accepts a pair of adjacency lists. For example, `{"left":[[1],[0]],"right":[[1],[0]]}` describes two directed two-cycles. In their tensor product, starting at `(0,0)` reaches `(1,1)`, while `(0,1)` is unreachable because both coordinates change at every step. An empty row is a sink, an empty factor has no vertices, and repeated destinations are parallel edges. Set `rightAccess` to `"stored"` to use an adjacency list or `"singlePass"` (the default) to return a fresh, consumable cursor from each graph query. Randomized runs and the bounded enumeration exercise both. A failure shrinks by deleting vertices or individual edges from either factor. [Replayable parity case](Suites/product-parity.json)

The left factor defaults to stored rows. Set `leftAccess` independently to `"stored"` or `"singlePass"`. For example, `{"left":[[0]],"right":[[0]],"leftAccess":"singlePass","rightAccess":"stored"}` reverses the defaults.

While reading one incoming or outgoing product row, the probe reports a second request for the same single-pass factor row, even when it is empty. A new product row or a separate search can request fresh cursors. Shrinking keeps both access choices.

The grid suite shows how a fixed case can also supply the fixture for a Swift test of the checker itself. [One-way weighted grid](Suites/weighted-grid.json)

The loader checks declarations against every selected algorithm. For example, a parallel-edge recipe is incompatible with adjacency-matrix distances, and a negative edge is incompatible with Dijkstra. A saved finding contains the concrete input, the generator ID, and the base algorithm for replay after the suite has moved or been removed. Keep minimized findings as version-1 records in `Corpus/` to preserve their original output and seed.

## Adding an algorithm or a new type of input

**Add an algorithm** by pairing a worker operation with a scenario. For a graph algorithm that returns an existing result shape, declare it with the matching family and input profile in the shared catalog. Implement its call in the corresponding probe file, or supply a `WorkerOperation(id, setup:run:)` to `graphWorkers(custom:)` when it needs different setup. For a new output shape, supply an independent closure to `operation.scenario(check:)` and pass the result to `graphScenarios(custom:)`. Each registry accepts additions and explicit replacements by ID. To use declarations with a custom algorithm catalog, pass it to `GraphSuite.load` with the installed scenario registry. Generated variants inherit that registry’s checker, worker and reducer. The setup closure receives the decoded input for each request. The scenario's checker receives the original input and the worker's JSON output. [Graph worker registration](Sources/GraphProbe/GraphWorker.swift) · [Independent path checks](Sources/GraphVerification/PathContracts.swift)

**Use a different input type** by registering a `VerificationScenario` for any `Codable` type. Supply `generate` and `check`, then opt into validation, a reducer, peer comparisons, or custom report details as needed. Register a `WorkerOperation` with the matching ID or set `workerOperation:` explicitly. Plugins are Swift declarations composed when the verification package builds. The engine tests contain a runnable example with a word-list fixture and an unrelated numeric scenario in the same run. [Scenario and replay example](Tests/VerificationEngineTests/PluginTests.swift) · [Worker setup example](Tests/VerificationEngineTests/WorkerTests.swift)

## Reading run results

The terminal shows the name and outcome of each fixed case, then one line per generated scenario. The final counts cover every evaluated input, including repeated violations of the same contract. Reduction probes are counted separately.

| Output | Contents |
|---|---|
| `summary.md` | Overall pass and failure counts, reduced findings with replay commands, a table of fixed cases, and expandable scenario results. |
| `report/findings.json` | Structured findings and per-scenario results. `replayResults` contains the name and outcome of every executed fixed case. `generatedFailures` counts every failing draw, and `firstGeneratedFailure` identifies the first one. |
| `report/junit.xml` | A JUnit test for every fixed case and one per generated batch. A failed batch includes its first failing example, expected and actual output, the failure count, and its seed. |

Discovery writes to `results/`. A replay or a focused `--case` run writes to `results/replay/`. Use `--report-dir PATH` to choose another directory.

## Reading a failure

Open `Verification/results/summary.md` after a discovery run. Each finding includes the reduced graph in insertion order, the query, expected and actual values, and the first violated check. Edge IDs distinguish parallel edges. A path discrepancy can include one independently verified optimal route. A coloring discrepancy identifies the conflicting edge and the colors assigned to its endpoints. When several outputs would be correct, the expected value describes the requirement or the set of valid choices.

Each finding has a shell command that embeds the entire reduced input. Paste it at the repository root to reproduce that case with `Verification/run --replay -`. The command runs without the search seed or the original corpus file. Replay-only runs write a fresh `results/replay/summary.md`. Both modes also write `report/findings.json` beneath their report directory, with full Swift output, structured comparisons, input, tool versions, library revision and source locations. Use `--report-dir PATH` to choose another destination. Both reports use the current probe and checker on every replay.

After a semantic failure the runner tests order-preserving deletions against Swift. For bipartite inputs it preserves the order within each partition and reassigns even and odd IDs independently. It keeps the failing contract and, for pair-specific checks, the same original vertex pair. Remaining vertices and edges are renumbered. Query sources, goals, per-vertex heuristic estimates and grid locations follow their vertices. Grid cells keep their coordinates, and relative vertex ranks are preserved. For inputs with at most nine vertices and edges combined it checks candidates in increasing vertex count, then edge count, until it finds the smallest valid reproducer within those deletions. Larger inputs use single deletions up to a budget of 128 additional probes. The report states the reduction actually established. Edge weights, capacities and other parameters are held fixed during this pass. Process failures retain the original input.

For operations with compatible strategies, the reporter runs alternatives on the reduced input and checks each against its own contract. A hierarchy discrepancy uses the specific failing pair for the point-to-point comparison. The JSON includes each alternative’s observed output on success or the discrepancy on failure. A Swift source pointer identifies code to inspect for a recognized symptom.

## Contracts

For a spanning forest, first check whether the selected links form a minimum forest. Then reconstruct both directions of each selected link from the input. This permits any optimal choice among tied edges. The probe records incidence `2i` for input edge `i` and `2i + 1` for its reverse. Bridge and cut membership use the same numbering and must recognize both directions. Forest rows can appear in any edge order. Each incidence must occur once in its source’s outgoing row and once in its destination’s incoming row. Endpoint and membership queries must reject both directions of every unselected edge, even if a parallel link was selected.

| Operations | Reference or witness check |
|---|---|
| BFS and DFS search and eager traversal | Ordered adjacency-list BFS levels and visits, DFS discovery and finish order, and examined edge IDs including parallel edges, loops and non-tree edges. Filtered searches report a permitted original-edge path and its depth. DFS depth is measured in its discovery tree. |
| Iterative deepening, bounded and multi-source reachability | First visits by minimum hop depth, depth cutoffs, union of independently bounded reachable sets, minimum distance from any start, duplicate and empty source lists |
| Best-first, Dijkstra, uniform-cost and A* search | Best-first chooses the lowest-ranked available vertex. Weighted searches check every settled vertex, reconstructed path and distance against an independent distance table. Priorities are nondecreasing for Dijkstra, uniform-cost search and A* with a consistent heuristic. Equal priorities can appear in either order. |
| Point-to-point, predicate goals and weighted grids | Cheapest original-edge route to the destination or any matching goal. A* runs with zero, consistent and admissible but inconsistent heuristics. Filtered orthogonal `GridGraph` cases exercise walls, one-way passages and weighted movement with Dijkstra and Manhattan A*. |
| Distances, all pairs, contraction hierarchies and orbits | Hop, weighted and filtered endpoint distances, matrix, CSR and COO storage, reversed and undirected views, reachable negative cycles, saved Bellman–Ford and SPFA paths queried from every possible source, all-pairs distance and path reconstruction, successor iteration and cycle bounds |
| All paths, all shortest paths and k shortest paths | Independent enumeration of vertex-simple routes by original edge ID. Valid ties are interchangeable at the k-th cost boundary. Same-endpoint behavior follows the public operation. |
| Graph products | Generate two independent directed multigraphs of up to four vertices each. For Cartesian, tensor, strong and lexicographic products, compute each ordered pair’s multiplicity from the two factor adjacency matrices. Check vertex and edge enumeration, incoming and outgoing incidence, degrees and BFS distances from every product vertex. The verifier tests also enumerate all 361 pairs of directed factors with zero through two labeled vertices and optional loops for each product and all four combinations of stored and single-pass factors. |
| Path relations across representations | Measure BFS hops, DFS reachability, Dijkstra distance and the cost and continuity of an A* path on both the original adjacency list and a transformed graph. Reversing all edges and exchanging endpoints, relabeling into CSR, and coalescing parallel edges by minimum weight into a matrix preserve all four results. Subdividing each edge in COO preserves cost and doubles minimum hops. Independent reference distances check both sides, so a shared implementation error can also be detected. |
| Components, graph properties and topological order | Weak and strong partitions, caller-owned component labels, weak components and bipartiteness on both directed graphs and undirected views, cycles, tree and connectivity decisions, topological order as a permutation satisfying every arc |
| Articulation points, bridges, spanning forests and global cut | Cut vertices and original bridge IDs, component-spanning acyclic forest of minimum weight with exact incidence rows and edge lookup, enumeration of all nontrivial cuts and their crossing edges |
| Maximum flow, minimum-cost flow and matching | Per-edge capacity, net flow conservation, max-flow/min-cut equality, minimum cost at the deliverable demand or maximum flow, feasibility and a legal maximum-cardinality matching |
| Eulerian and Hamiltonian paths and cycles | Existence including disconnected cases, edge or vertex coverage, closure and exact witness incidence |
| Coloring, cliques, vertex ordering and community detection | Proper coloring, maximal clique enumeration, ordering permutations, minimum-degree removal order, reverse Cuthill–McKee breadth levels and neighbor ordering, community partition and its reported modularity |
| Ordered greedy coloring on single-pass graphs | Check the standalone order and the actual assignment sequence for sorted, largest-degree-first, smallest-last and reverse Cuthill–McKee orderings. Recompute the first available color at each vertex, compare original edge IDs in order and count reads of each listing and incidence row. |
| Centrality | Out-degree, outward closeness, shortest-path fractions for betweenness, PageRank normalization and its fixed-point equation |
| Isomorphism, planarity and drawing | Bijection preserving directed multiplicities, exact decisions and Euler density on single-pass inputs, rotation-system validation, Kuratowski subdivision, intersection tests on default and observed drawings |
| Random graph generation | Seeded model-specific checks on vertex counts, legal endpoints, density extremes, attachment counts and ring rewiring |

The `eigenvector/incoming`, `eigenvector/weighted` and `eigenvector/reversed` cases supply single-pass incidence rows. The checker adds parallel strengths in a dense matrix and compares all four iteration snapshots and the returned scores. Empty and single-vertex graphs skip iteration.

Informed search cases store the heuristic table in the replay record. The generator uses distances to the goal to bound the estimates and also generates competing routes that can require reopening an expanded vertex. The verifier checks the returned route against an independent source-to-destination calculation. Multiple-goal queries accept any goal tied for the cheapest reachable cost. Grid queries store the grid width, cell IDs and permitted directed passages, so failures replay with the same geometry.

These are bounded checks of the listed operations. Exact algorithms must attain the optimum. Heuristics are checked against the guarantees they actually make. Each family can extend its generators and reference checks independently.

### Weighted community detection

Run `Verification/verify --only weightedCommunities --examples 2000 --seed 731 --candidates 8` to exercise sorted and largest-degree-first visits on directed graphs. Each vertex listing and incidence row is available once. Edge weights give the strengths, and half the input parameter gives the resolution.

For each vertex, the verifier tries every community connected by a positive-strength arc. It recounts all arcs for each proposed partition. Multiplying modularity by twice the squared total strength gives an exact integer score within the input bounds. A move must strictly improve this score and match the best available gain. Tied best moves are interchangeable. Zero total strength gives modularity zero and no moves.

The verifier also checks the visit order, strength reads, phase scores, convergence and saved groups. These checks cover the moves of single vertices and then of whole communities. Louvain can finish below the global maximum.

## Continuous discovery

Pull requests and pushes to main that change library sources, manifests, shared checks, verification files or the workflow run the checked-in `ci` profile. The nightly schedule uses `nightly` with a fresh seed. In **Actions → Algorithm verification → Run workflow**, select a profile and optionally enter a family or scenario ID, case name, seed, example count or candidate count. A case-name filter runs fixed cases only. The same selection works locally, for example `Verification/run --profile ci --only path/dijkstra --examples 100 --seed 42`. [GitHub Actions workflow](../.github/workflows/verification.yml)

Discovery first tries simpler weights, capacities, parameters and ranks while preserving the failure. It then applies the graph reductions described above. The saved JSON includes the operation, reduced graph, seed, observed output and violated contract. A crashed or timed-out probe is isolated from other families and its concrete input is saved. The job fails on either a new finding or a previously saved case that still fails. During discovery, new violated contracts are reported throughout the budget. The last quarter also revisits a known failing contract so a different graph can expose the same symptom.

Local discoveries go in `results/`. CI caches replayable discoveries. The job summary shows the case results and links to the `graph-verification` artifact. The artifact includes the full report, both JUnit files (verifier tests and algorithm checks), checked-in suites, and replay records when those outputs are available. If the job summary exceeds the size budget, it keeps the totals, seed and leading failures. A reviewed case can be copied into `Corpus/` for permanent replay independent of cache or artifact retention. Passing corpus cases remain regression tests after a fix.

Run the verifier’s tests with `swift test --package-path Verification` from the repository root. The regular library suite still runs with `swift test` and `swift test --enable-all-traits`.

## Check public API restrictions

After building Graphs, run [check-public-api](check-public-api) from the repository root. The script forwards its arguments to `swiftc -typecheck` so you can select the built module and its dependencies.

```sh
Verification/check-public-api -I "$(Verification/modules-path)"
```

Each `check_client` call supplies a shared setup, a client that must compile and one or more expressions that must each fail to compile in isolation. Once the control compiles, the checker runs up to four independent compilers at a time and reports errors in declaration order. A rejected call needs exit status 1 and an error diagnostic. If the check names a required diagnostic, that text must also appear. Run `Verification/test-public-api` to exercise mixed compiler outcomes without building the package.

Run [check-public-dependencies](check-public-dependencies) on the same build to
confirm that no public declaration names a type from Swift Collections.

Keep the successful client close to the rejected expressions so it exercises the same imports, declarations and graph types.

To check grid routes without Pathfinding, build with only the GridGraph trait.
The grid must support breadth-first search. Jump Point Search and Theta* must
name the missing trait even when a caller supplies a predicate or observes cells.

```sh
swift build --target Graphs --traits GridGraph -Xswiftc -warnings-as-errors
CHECK_GRID_TRAITS=1 Verification/check-public-api -I "$(Verification/modules-path)"
```

For a default build, prefix the command with `CHECK_DEFAULT_TRAITS=1` to check that custom strategies can still use their protocols directly and that unavailable graph operations name their required traits.
