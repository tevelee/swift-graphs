# Benchmarks

Comprehensive performance benchmarks for swift-graphs, built on
[ordo-one/package-benchmark](https://github.com/ordo-one/package-benchmark).

This is a **standalone Swift package** (`Benchmarks/Package.swift`) that
depends on the parent library via a local path. Keeping it separate means
the benchmark dependency and its macOS 15+ platform requirement never
leak into the library's published surface, and the benchmark package can
enable every algorithm trait without forcing the same on library
consumers.

## Prerequisites

`package-benchmark` uses [jemalloc](https://jemalloc.net) for allocation
counts and resident-memory metrics:

```sh
brew install jemalloc           # macOS
sudo apt install libjemalloc-dev # Debian/Ubuntu
```

If jemalloc is not installed (or the Homebrew keg is broken), build with
`BENCHMARK_DISABLE_JEMALLOC=1` — wall-clock and CPU time will still be
reported but malloc-count and resident-peak columns are unavailable.

## Running

Use Swift 6.3 and release optimization for comparisons. Older Swift 6.2
toolchains can crash during release specialization. Debug runs can help
diagnose build or fixture problems, but their timings are unsuitable as
release baselines.

From the repo root, use a whole-name regular expression for filtering.

```sh
export SWIFT_DETERMINISTIC_HASHING=1
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter '.*Dijkstra.*'
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Storage/.*'
swift package --package-path Benchmarks benchmark list
```

The standalone package enables the `Full` trait. Commit changes to its
`Package.resolved` when intentionally upgrading the benchmark tool or its
dependencies. Library clients resolve their own dependencies.

## Adjacency list storage and live heap

On macOS, run [the storage client](Storage/main.swift) against each checkout
with the same release toolchain and dependency versions. Use a fresh build
directory so the linker sees only the library and its dependencies.

```sh
build=$(mktemp -d)
swift build -c release --target Graphs --scratch-path "$build"
swiftc -O -swift-version 6 -I "$build/release/Modules" Benchmarks/Storage/main.swift \
  "$build"/release/*.build/*.swift.o -o "$build/storage"
SWIFT_DETERMINISTIC_HASHING=1 "$build/storage"
```

Each graph has 10,000 vertices and 40,000 directed edges. In the regular
graph each vertex has four edges in each direction. The layered graph has
5,000 sources and 5,000 sinks, each with eight incident edges. Each shape
gets one warm-up and nine measured samples. Compare medians by shape,
alternating checkouts across runs.

The CSV columns are shape, live graph bytes, additional bytes after editing
a copy, construction time, degree scan time, undirected BFS time and vertex
removal time. Times are in nanoseconds. The client checks that BFS reaches
all vertices and that removing 16 nonadjacent vertices removes 128 edges.

Both byte counts are differences in Darwin malloc statistics for live
allocations across the process. The first excludes the temporary vertex
array. The second keeps the original graph alive while adding a loop to a
copy. These readings include allocator rounding and can vary with dictionary
capacity. Use the benchmark package for peak resident memory.

## SPFA reachability and live heap

On macOS, compile the [SPFA client](SPFA/main.swift) against a fresh release
build of each revision. Use the same client, toolchain and dependencies for
each comparison. Run from the checkout containing the client and set
`checkout` to the library revision to measure.

```sh
checkout=.
build=$(mktemp -d)
swift build --package-path "$checkout" -c release --target Graphs --scratch-path "$build"
swiftc -O -swift-version 6 -I "$build/release/Modules" Benchmarks/SPFA/main.swift \
  "$build"/release/*.build/*.swift.o -o "$build/spfa"
SWIFT_DETERMINISTIC_HASHING=1 "$build/spfa"
```

All cases list 262,144 vertices. A directed chain of unit-cost edges starts
at zero and reaches the first `reached` vertices. The rest are isolated.
Compare the 4,096 and 4,097 cases to see whether storage jumps when the
predecessor count reaches 1/64 of the listing. The last case reaches every vertex.

Each case warms up once and prints nine CSV samples. Compare medians by
`reached`, alternating revision order across runs. Each sample uses two
searches and checks all distances and predecessor edges in both.

- `first_bytes` and `last_bytes` measure live heap when SPFA examines the
  first and last reachable vertices. `retained_bytes` measures live heap
  after the search returns with the result still alive. All three are
  changes from immediately before the observed query. Darwin reports
  process-wide allocations including allocator rounding. These samples
  can miss temporary allocations during resizing.
- `search_ns` times a separate search in nanoseconds without observation,
  heap sampling or result validation in the timed interval.

## Client compilation

Measure how long a small application takes to build with the default traits.
The [client](Compilation/main.swift) checks an unweighted distance and a weighted
shortest path after every build. Each edit changes the intermediate station.
After timing the build, the script runs the executable and checks the station
it reports. A stale executable fails the run even when the distance is correct.
Run from the repository root with Swift 6.2 or newer.

```sh
python3 Benchmarks/Compilation/measure.py
python3 Benchmarks/Compilation/measure.py --core --build-stats
python3 Benchmarks/Compilation/measure.py --pathfinding-only
python3 Benchmarks/Compilation/measure.py -c release /path/to/baseline .
```

The release comparison builds the same client source against both checkouts.
Keep the explicit `using: .bfs()` in the route fixtures so they also compile
against 0.14.0, which requires a strategy for `shortestDistance`.

The [core client](Compilation/Core.swift) disables the default traits and checks
both directions of an unweighted route. Use `--core --build-stats` to see which
dependencies compile in this configuration. On Swift 6.3 and newer the clean
build should omit `HeapModule`. The generic weighted query requires Pathfinding,
so `--generic` cannot be combined with `--core`.

Each checkout gets a temporary client package. The script resolves dependencies
before timing, then alternates checkout order across three runs. It times a clean
SwiftPM build and three edits to the client alone. The script sets
`SWIFT_DETERMINISTIC_HASHING=1` for the timed `swift build` commands to keep
SwiftPM from reordering trait flags such as `-DConnectivity` and `-DPathfinding`
when it replans a build. A change in flag order can trigger a rebuild of Graphs
even when only the client changed. The first edit can still include extra build
planning or recompilation. Compare the later edits separately.
Keep the machine idle and check the resolved dependency versions before comparing
revisions. Shared compiler caches can stay warm between builds.

### Consumer size and graph views

Measure the same Release client against two checkouts. Start with an import,
then add the two-hop query, then exercise the [graph views](Compilation/Views.swift).

```sh
python3 Benchmarks/Compilation/measure.py -c release --core --import-only --output import.json /path/to/baseline .
python3 Benchmarks/Compilation/measure.py -c release --core --output route.json /path/to/baseline .
python3 Benchmarks/Compilation/measure.py -c release --core --views --build-stats --output views.json /path/to/baseline .
```

On macOS and Linux, each Release run records `executable_bytes` for the
last edit. `linked` is the SwiftPM executable. `stripped` measures a copy
after `strip -S -x` on macOS or `strip --strip-unneeded` on Linux. `text`
is the machine code in `__text` or `.text`, read with `size`. Install the
platform's binary utilities before running. Compare sizes on the same
platform, with the same toolchain, dependencies, flags and fixture. A
shipping app can already link some of the dependencies.

`--import-only` still prints the edited station. `--views` runs the final
executable again with deterministic hashing. It builds 128 rows of 129
edges, including a parallel link, and checks each result outside the
timed interval. Cold queries include cache creation. A counted row
provider checks that cold lookups read one row per source and warm lookups
never reopen a row. After one warm-up, `view_nanoseconds` retains nine
samples per query in rotating order. Compare medians across alternating
runs. Repeat apparent regressions on an idle machine before drawing
conclusions. Use the complexity tests to check how many rows a query reads.

To measure the cost of using several graph types with the same vertex and
edge descriptors, run the [memoized views client](Compilation/MemoizedViews.swift)
separately.

```sh
python3 Benchmarks/Compilation/measure.py -c release --core --memoized-views --build-stats --output memoized.json /path/to/baseline .
```

A keyed graph and its reversed, filtered, induced, ordered and computed
property views each have their own cache. Compare `frontend_instructions`
for the client and the stripped executable size. The runtime samples cover
constructing a fresh cache and reading its first outgoing row,
eviction with room for 16 of 64 vertices, repeated reads of populated rows
and a full refill after invalidation. Every query checks its degree sum.

### Reducing the size of a standalone executable

Traits select which features Swift compiles. A standalone command-line
tool can also let the linker remove public symbols that nobody calls.
Try this in the **executable package** when all Swift clients of those
symbols are linked into the same executable.

```sh
swift build -c release -Xswiftc -Xfrontend -Xswiftc -internalize-at-link
```

On macOS, if the executable needs **no** exported symbols, try the Apple
linker's stricter setting as well.

```sh
swift build -c release -Xswiftc -Xfrontend -Xswiftc -internalize-at-link \
  -Xlinker -no_exported_symbols
```

Both commands affect the whole build, including dependencies. Keep these
flags out of reusable packages. Skip them for libraries, plug-in hosts,
or programs whose symbols other images look up at runtime. Missing exports
can surface only when a client loads or calls them.

Compare with a plain `swift build -c release` on the same toolchain.
After each build, run the executable's integration tests and measure a
stripped copy of the binary. On macOS, substitute your product name below.

```sh
copy=$(mktemp)
cp "$(swift build -c release --show-bin-path)/MyTool" "$copy"
strip -S -x "$copy"
wc -c "$copy"
rm "$copy"
```

For example, the [two-hop client](Compilation/Core.swift) with no traits
using Apple Swift 6.3.3 on arm64 macOS measured 4.66 MB stripped,
2.92 MB with internalization and 2.35 MB with both options.
Your results depend on the code and dependencies you link.

This targets shipped size. Swift still compiles the enabled algorithms.
The frontend option is toolchain-specific. Check
`swiftc -frontend -help-hidden` when upgrading Swift.

### Optional client fixtures

For the same client with all optional capabilities, add `--full`. Use
`--generic` to append [a generic route query](Compilation/Generic.swift)
that infers the strategy and cost from the graph and checks its answer against
the concrete call. With `--full`, add `--ranking` to compile and run
[weighted PageRank and eigenvector queries](Compilation/Ranking.swift).
The client checks one step of each calculation. Compare the same fixture on
each revision. To isolate the extra client work on one revision, compare
`--full` with `--full --ranking` and inspect the Client instruction counts.

```sh
python3 Benchmarks/Compilation/measure.py -c release --full --ranking --build-stats --output ranking.json /path/to/baseline .
python3 Benchmarks/Compilation/measure.py -c release --generic --output default.json /path/to/baseline .
python3 Benchmarks/Compilation/measure.py -c release --generic --full --output full.json /path/to/baseline .
```

Use `--full --queries` to compile and run [three generic helpers](Compilation/Queries.swift).
The first needs only outgoing edges to find a departure station. The second
also lists vertices to find the center. The third uses the same rows and
vertex list with hashable edge descriptors to compute maximum flow. Compare the same checkout
with and without `--queries` to measure the extra client work. When comparing
revisions, both must support all three query spellings.

```sh
python3 Benchmarks/Compilation/measure.py --full --build-stats --output base.json .
python3 Benchmarks/Compilation/measure.py --full --queries --build-stats --output queries.json .
```

The optional JSON records the compiler, build environment overrides, resolved
dependency pins, build times in seconds and any edits where SwiftPM reported
recompiling Graphs. To measure how much work each module contributes, run

```sh
python3 Benchmarks/Compilation/measure.py -c release --build-stats --output builds.json /path/to/baseline .
```

With `--build-stats`, each run includes a `build_frontends` array in the same
order as `build_seconds`. Each entry groups Swift frontend jobs by module.
For example, compare `build_frontends[0].Graphs.instructions` for clean builds
and `build_frontends[3].Client.instructions` for the final edit. A module
absent from an edit emitted no frontend report. A module with a `null` total
had at least one job without a usable instruction count. The totals cover
Swift frontend jobs only, excluding SwiftPM planning and linking. Collecting
statistics adds overhead, so compare timings with the same setting on both
revisions. Leave it off for ordinary timing runs.

After the last edit, a separate optimized compiler invocation always emits Swift intermediate
language (SIL) using the existing modules. This probe records the following
measurements alongside the build times.

| Measurement | Interpretation |
| --- | --- |
| `frontend_instructions` | CPU instructions for the optimized client frontend job through SIL emission |
| `semantic_instructions` | CPU instructions spent on semantic analysis |
| `sil_optimization_instructions` | CPU instructions spent optimizing SIL |
| `semantic_seconds` | Time in semantic analysis, including type checking |
| `constraint_scopes` | Constraint solver scopes, an indicator of inference work |
| `specialized_functions` | Functions marked `// specialized` in the optimized client SIL, including dependencies |
| `optimized_sil_seconds` | Elapsed time for the entire probe, including compiler startup and SIL output |

The two phase counts are part of the frontend total. Compare counters on
the same machine and toolchain. Compiler statistics and SIL
comments can change across versions. A missing frontend counter appears as
`null`. The cost of specialization alone cannot be inferred from elapsed time.

The manual [Client compilation workflow](../.github/workflows/client-compilation.yml)
compares a stable version tag from the selected revision's history with
that revision. Ordinary, generic and optional Core clients run in separate jobs.
Each job measures both revisions on the same runner. Compare timings within
a job. Select `build_stats` to collect the per-module counts in the workflow.
The `client-compilation` artifact contains the commit IDs and four reports for ordinary and generic clients with
default and full traits. Select `core_consumers` to include the import, route and
view reports with empty traits. Start with the two later edits and check for library
rebuilds before investigating differences.

## Planarity and embedding

The [embedding fixtures](PlanarEmbedding/main.swift) measure a planarity decision
and a complete embedding on 4,096 vertices. Each sample starts with a fresh
engine and an existing adjacency list. The probe reports the median of seven
samples in milliseconds and checks the rotation after timing.

```sh
algorithms=Sources/Graphs/AlgorithmImplementations
scratch=$(mktemp -d)
swiftc -O -whole-module-optimization "$algorithms/PlanarEmbedding/LeftRightPlanarity.swift" \
    "$algorithms/PlanarDrawing/PlanarDrawingCore.swift" Benchmarks/PlanarEmbedding/main.swift -o "$scratch/embed"
SWIFT_DETERMINISTIC_HASHING=1 "$scratch/embed"
```

Compile the same fixture against both checkouts. Pass `--rotations` to each
executable and compare the output with `cmp` to check clockwise order.

## Planar drawing

To isolate coordinate placement from planarity testing and embedding, compile
the [rotation fixtures](PlanarDrawing/main.swift) with the drawing core.
Each shape has 4,096 vertices. The probe checks every result against a warmup
and reports median milliseconds across 15 drawings.

```sh
core=Sources/Graphs/AlgorithmImplementations/PlanarDrawing/PlanarDrawingCore.swift
scratch=$(mktemp -d)
swiftc -O -whole-module-optimization "$core" Benchmarks/PlanarDrawing/main.swift -o "$scratch/draw"
SWIFT_DETERMINISTIC_HASHING=1 "$scratch/draw"
```

For a comparison, compile the same fixture with the other checkout's core.
Run both executables with `--coordinates` and compare the output with `cmp`
to check every point in vertex order.

## What's covered

The [algorithm reuse measurements](AlgorithmReuse.md) compare changes to DFS, BFS, disjoint sets, path reconstruction, coloring, vertex ordering and DAG routes in release builds on Swift 6.3.3.

Benchmarks are grouped by algorithm family. Names follow
`<Family>/<Algorithm>/<shape>-<size>-<density>`.

| File                    | Family                              | Algorithms                              |
|-------------------------|-------------------------------------|-----------------------------------------|
| `AStarRows.swift` | A* outgoing rows | Ordinary and cancellable searches on stored graphs |
| `ShortestPath.swift`    | Single-source / single-pair         | Dijkstra, IDA*, BidirectionalDijkstra, BellmanFord, SPFA |
| `BidirectionalPrecision.swift` | Bidirectional Dijkstra | Exact fractions, rounding and integer controls |
| `Routing.swift` | Route queries and repairs | Jump Point Search, ALT, contraction hierarchies, D* Lite, LPA*, Pareto paths |
| `DijkstraMemoization.swift` | Repeated distance queries | Uncached, cold, warm and capacity-one Dijkstra result maps |
| `Communities.swift`     | Community detection                 | Louvain, link strengths and move observation |
| `AllPairs.swift`        | All-pairs shortest paths and distance rows | FloydWarshall, Johnson, BFS, Dijkstra, DAG                  |
| `GraphML.swift` | GraphML import | Structure and property reads with unused keys |
| `MinimumCostFlow.swift` | Minimum-cost assignments            | Successive Shortest Paths               |
| `Isomorphism.swift` | Exact graph isomorphism | Candidate scans, late backtracking and color refinement |
| `Matching.swift`        | Bipartite matching                  | Hopcroft–Karp, indexed partner map, Hungarian assignment |
| `DOTReader.swift` | DOT input | Path with inherited defaults at two nesting depths |
| `SearchSnapshots.swift` | Traversal state and frontiers | Visit retention, streaming, reconstruction and distances |
| `PathVerification.swift` | Saved paths | Verify 256 or 4,096 steps on unindexed ordered edges, directly and through task cancellation. Only verification is timed. |
| `ResidualFlow.swift` | Residual networks | Dinic, Edmonds–Karp, Ford–Fulkerson and minimum-cost flow |
| `LazyResults.swift` | Result consumption | Eager, prefix and full collection |
| `MultiSource.swift` | Searches from several roots with `search(fromAnyOf:using:)` | Distances, visits, paths, forests and flow fields with BFS, Dijkstra, uniform cost and Dial |
| `StateExpansion.swift` | State transitions | Ordinary, cancellable, memoized, filtered and nested rows |
| `BreadthFirstGoals.swift` | BFS distance to a goal | Discovery, observation and cancellation checks with parallel edges |
| `Generation.swift` | Random graph generation | Barabási–Albert with and without observation, Watts–Strogatz ring construction and rewiring |
| `IterativeDeepening.swift` | Depth-limited passes, replay and retained results | Iterative deepening DFS |
| `Traversal.swift`       | BFS, DFS, visitor overhead          | BFS, DFS                                |
| `DepthFirstRows.swift` | DFS row examination and lazy search | Branching, dense and parallel rows, observation, policy and discovery limits |
| `BoundedDFS.swift` | Depth-limited DFS | Cross edges, shorter routes and cancellable lazy search |
| `Connectivity.swift`    | (S)CC, articulation points          | DFS CC, Kosaraju, Tarjan, partition indexing, Tarjan AP, cycle witnesses, Eulerian cycle eligibility |
| `MST.swift`             | Spanning trees and forests          | Kruskal, Prim, Borůvka                  |
| `MinimumCut.swift`      | Global minimum cuts                 | Stoer–Wagner, phase observation         |
| `TopologicalSort.swift` | DAG ordering                        | Kahn, DFS, generations, reduction, path counts, longest paths, label propagation |
| `JSON.swift` | JSON serialization | Integer, string, optional string and mixed properties |
| `Coloring.swift`        | Vertex coloring                     | Greedy, DSatur, Welsh–Powell, sequential, smallest-last ordering |
| `Centrality.swift`      | Centrality measures                 | Degree, PageRank, Eigenvector, Betweenness, Closeness, distance metrics |
| `Complement.swift` | Complement graph queries | First missing ordered pair and all missing pairs |
| `DOT.swift` | DOT serialization | Plain, decimal and quoted vertex identifiers |
| `FilteredRows.swift` | Filtered undirected views | Symmetry checks and incoming row replay with and without cancellation |
| `HubRemoval.swift` | High-degree vertex edits | Star and parallel edge removal, bipartite partition moves |
| `Storage.swift`         | Edge-storage backend comparison     | Dijkstra, BFS, insertion and bulk construction |
| `StorageDegrees.swift`  | Uncached degree queries             | COO in- and out-degree, binary in-degree |

Sizes are deliberately conservative on the O(V·E) and O(V³) algorithms
(BellmanFord, Betweenness, FloydWarshall) so the full suite runs in
single-digit minutes.

### Random graph generation

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Generation/.*'
```

Each sample starts with an empty adjacency list and resets SplitMix64 to seed
42. Only the call to append the graph is timed. The checks afterward verify
vertex and edge counts and reject loops and repeated unordered pairs.

- Barabási–Albert compares the same graph with and without an observer that
  counts the candidates reported at each draw. The three workloads request
  one, four or 120 targets per new vertex, capped by the number of earlier
  vertices. The observed cases check the total as the candidate lists shrink.
- Watts–Strogatz builds a ring without rewiring, then exercises 20% and 100%
  rewiring on equal-sized sparse rings. The dense case leaves just one
  unconnected neighbor per vertex before rewiring. Compare allocation counts
  as well as time to see the cost of checking pairs.

### Partition indexing

`Connectivity/Partition/10k` measures construction of a `VertexPartition`
from 10,000 integers in listing order. The three cases split the same
vertices into 1, 100 or 10,000 equal groups. Setup builds the nested arrays
and checks every membership separately from the timed construction. Compare
allocation counts across the cases to spot costs that grow with the number
of groups even when the number of vertices stays fixed.

### JSON properties

`Serialization/JSON/.*` measures compact JSON reads and writes separately
on a directed cycle with 1,024 vertices and 1,024 edges. Both domains
use the same selection. Compare the integer control with strings, present
optional strings and all three together. The labels include Unicode text
and the notes include escaped quotes.

Setup reads all three properties back to check both stored values and
defaults for omitted properties. Each timed read starts with an empty
graph. After timing, reads check every endpoint and value, and writes
compare UTF-8 bytes with the validated document.

### Iterative deepening DFS

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Traversal/IDDFS/.*'
```

The 200-vertex chain takes 200 passes. Compare wall time and allocations
for the same case across revisions. The `chain` search collects vertex IDs,
`prefix` stops after ten results, and `eager` builds the traversal result.
The `retained` case keeps all search results and checks each snapshot's
depth and whether its successor was still undiscovered.

On the chain, a pass with limit `d` examines `d + 1` vertices and accepts
`d` tree edges. The `observed` case checks 20,100 examinations and the
`policy` case checks 19,900 traversal decisions. The `replay` case generates
rows on demand and records each read. Every row must open exactly once.

The 1,023-vertex binary tree and star visit the same number of vertices
in ten and two passes respectively. Input construction and result checks
are outside the timer. Timing includes any provider, observer or policy
work performed during the search.

### Breadth-first goal queries

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'BFSGoals/.*'
```

Each query follows a chain of 4,000 steps. One or eight parallel edges
connect consecutive vertices. Extra edges increase the number of repeated
lookups while the shortest distance stays fixed. The discovery case stops
at the first edge reaching the goal. The observed case examines the goal
and counts all 4,001 visits.

Ordinary and cancellable queries both run inside a task. No case requests
cancellation. Compare the same mode and edge count across revisions to
measure the cost of checking for interruption. Each sample verifies the
distance and the expected observer count after timing.

### Depth-first traversal and lazy search

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Traversal/DFS/rows/.*'
```

Compare wall time and allocations for the same case across revisions.
The 8,191-vertex chain, complete binary tree and star have the same number
of edges. They differ in how many rows remain open while DFS descends.
The parallel chain repeats each edge eight times. The dense graph starts
with a 300-vertex chain, then adds every ordered pair, including loops.
Keeping each successor first makes the search descend the full chain.

The eager cases check vertex order and the full sequence of examined
edges after timing. On the chain, `postorder` reverses the vertices but
keeps the edges in examination order. The `budget` case stops after 4,096
discoveries and examines 4,095 edges. The `observed` and `policy` cases
each check 8,190 calls.

The lazy cases consume the same chain and dense inputs without retaining
snapshots. `lazyCount` counts chain results. `lazyChain` and `lazyDense`
sum vertex IDs so each result's current vertex is read. Check these
separately because counting and reading results can have different costs.
Graph setup and result validation are outside the timed region.

### Depth-limited DFS

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Traversal/DFS/bounded/.*'
```

Compare wall time and allocations for the same case across revisions.
The `cross` graph has 256 children of one root. Each child links to every
earlier sibling, giving 32,640 cross edges. Those routes reach depth two.
At limits one and two, the candidate is already at or beyond the limit.
At limit ten, the configured limit alone cannot rule out reopening. The
deepest visit is still at depth one, so no cross edge offers a shorter
route. Compare the three limits to see whether a looser bound adds work.
The observed cases count every cross edge.

The `branches` graph has 2,048 three-edge paths from one root. DFS visits
all paths before taking direct shortcuts to their middle vertices. At
limit two, each shortcut reopens a vertex and unlocks its leaf. The eager
case checks all 8,192 tree edges, including the shortcuts. Both eager and
lazy cases check the order of the 6,145 distinct vertices. The
`unboundedLazy` control reaches each leaf on its first descent.

Each branch case runs in a task with either the plain graph or a
cancellable view. Cancellation is never requested. Lazy cases include
collecting the vertices into an array. Setup and result checks happen
outside the timed region.

### Breadth-first search from two roots

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'BFSForest/.*'
```

Both graphs have 4,096 vertices. In `disjoint`, each root starts its own
chain of 2,048 vertices. In `shared-tail`, both roots lead to the same
chain of 4,094 vertices. Each sample collects the visited vertices and
checks the entire order after timing. Graph construction is outside the
measurement.

Both policies accept every edge offered to them. The endpoint policy can
share one discovery table. The contextual policy keeps a tree per root
because it can inspect the route so far. On the shared tail it expands
each chain vertex twice while yielding it once. Compare wall time and
allocations for the same shape and policy across revisions.

### Searches from several roots

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'MultiSource/.*'
```

Four roots share one search over 10,000 vertices. Each case calls a public
entry point, so the benchmark target has to specialize the whole search. If one
step cannot be specialized, every visit runs generic code and the search takes
several times as long. Each sample checks its result inside the measurement.

### State expansion

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Expansion/.*'
```

Each sample scans a row of 4,096 outgoing edges 32 times inside a Swift task.
The outer transition accepts every edge or one in eight. The ordinary case
provides a reference for the cost of opting into cancellation. The other
four cases use a cancellable graph directly, memoize its row, filter its
vertices or apply a second expansion. No task requests cancellation.
Row construction happens before timing. Each sample checks the sum of the
accepted edge IDs afterward.

### Residual flow networks

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'ResidualFlow/.*'
```

All edges have unit capacity and unit cost. Compare wall time and allocation
counts for the same shape and strategy across revisions. The measurement
includes building the residual network and computing the result for the
specified source and sink. Setup
builds the input graph once. After each sample, the benchmark checks the
flow value and verifies the maximum-flow certificate or checks feasibility
and total cost for minimum-cost flow.

| Shape | Network | Maximum flow | Minimum cost at maximum flow |
| --- | --- | ---: | ---: |
| `chain` | 4,096 vertices on one directed path | 1 | 4,095 |
| `isolated` | One direct edge and 4,094 isolated vertices | 1 | 1 |
| `dense` | 64 vertices with both directions between every pair | 63 | 125 |
| `wide` | 4,094 disjoint two-edge paths sharing only their terminals | 4,094 | Dinic only |

The chain and isolated cases keep the vertex count fixed while changing
how many rows contain arcs. In the dense case, one unit travels directly
and 62 more travel through distinct intermediate vertices. The wide case
exercises repeated pushes in a single Dinic blocking flow.

### Bidirectional Dijkstra precision

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'ShortestPath/BidirectionalDijkstra/precision/.*'
```

Compare wall time and allocations for the same case across revisions.
The `double` and `float` cases use exactly representable steps of 0.25.
The `rounded` case uses 0.1 in `Double` to exercise the switch to forward
search when regrouping additions could change the distance. The `integer`
control uses unit costs and skips floating-point precision checks.

| Shape | Graph | Expected route |
| --- | --- | --- |
| `chain` | 4,096 forward edges | The entire chain |
| `dense` | 192 forward edges plus edges from each nonterminal vertex to every earlier vertex | The entire chain |
| `fan` | 2,048 forward edges plus shortcuts from 0 to vertices 1 through 2,047 | 0 → 2,047 → 2,048 |

Each sample times one query including path reconstruction. Graph and
search setup happen before timing. After timing, each sample checks the
vertices, original edge descriptors and total distance. The expected cost
uses repeated addition in travel order to preserve rounding.

### Dijkstra distance maps

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'ShortestPath/Dijkstra/map-.*'
```

These cases compute all distances on 1,501 vertices.
Each step costs one. A shortcut skips a vertex. In `equal`, every edge costs one.
In `once`, only the first shortcut costs three. In `repeated`, every shortcut
costs three, so two ordinary steps repeatedly improve a queued distance.
Each sample checks every distance after timing the search.

Use the filter `ShortestPath/Dijkstra/heap-.*` to isolate heap cleanup.
One source offers 16,384 edges in descending cost order to 1, 16 or 16,384
destinations. A budget of one rolls back every tentative distance. The larger
budget settles every reachable vertex. With one destination the heap then holds
16,383 superseded offers. With distinct destinations there are none.

### Global minimum cuts

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'MinimumCut/.*'
```

Each stored edge represents one unit-weight link in an undirected view.
The 160-vertex cases exercise different numbers of ties during candidate
selection. Isolates have cut weight zero, the path and star have weight one,
and the cycle has weight two. Compare the path with its observed counterpart
to measure the cost of counting every Stoer–Wagner event.

The 96-vertex complete graph has cut weight 95. Two cliques of 48 vertices
joined by three parallel links have cut weight three because splitting either
clique costs at least 47. Together these cases exercise dense adjacency updates
and parallel links during contraction.

Wall time and allocations cover the minimum-cut query. Fixture setup and checks
of the cut weight, both partitions, ordered crossing edges and observed event
count run outside the timer.

### Routing

- Jump Point Search uses an open grid and a seeded grid with a 25% chance of
  blocking each eligible cell. The top and right boundaries stay open.
- Contraction hierarchies separate preparation and restoration from distance
  and path queries. A cycle measures repeated queries. A hub with 256 outgoing
  edges tests whether a query stops once it has the best distance. A chain
  ending in a cost of 2⁵³ forces forward search for floating-point sums.
  Queries stay on the unit-cost prefix.
- ALT times two-landmark preprocessing separately from eight A* queries that
  share an index.
- On a 2,000-edge path, increase the cost of the first or last edge, query,
  restore the cost and query again. D* Lite and LPA* start with a primed
  planner. Dijkstra computes both distances from scratch.
- The parallel-edge cases time planner creation and the first distance query
  over 128 alternatives, with the cheapest edge inserted last.
- The clique cases use an isolated endpoint to make both planners settle
  all 32 vertices of a complete directed graph with unit costs.
- Pareto paths use 32 or 128 branches with opposing costs. Compare requesting
  the first route with collecting all nondominated routes at each width.

### Centrality

`Centrality/DistanceMetrics` measures one BFS per source on a 500-vertex
sparse graph. It reads both radius and diameter from the same
`graph.eccentricities(using: .bfs())` result.

Compare ranking and routing queries with the same filter on both revisions.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Centrality/(PageRank|Eigenvector)/.*|Routing/ContractionHierarchy/.*'
```

PageRank runs to its default stopping condition or uses a fixed budget of
one or 100 steps. One step emphasizes setup costs. The longer run includes
repeated updates. Eigenvector centrality runs for 100 steps. Both fixed-budget
series compare uniform strengths with stored edge weights on the same seeded
5,000-vertex graph. Graph construction and checks for normalization and the
score at vertex 33 are outside the timed interval.

### Spanning trees and forests

Kruskal, Prim and Borůvka each run three queries. The seed-42 fixture has
5,000 vertices in 87 components, including 82 isolates. Its 9,999 undirected
links are stored in both directions. Keep the query and graph shape together
when comparing numbers across versions.

| Case | Expected result |
| --- | --- |
| `MST/<strategy>/undirected-5k-d8` | A whole-graph tree query returns `nil` on this disconnected input. |
| `MSF/<strategy>/undirected-5k-d8` | A forest retains all 5,000 vertices and selects 4,913 links. |
| `MST/<strategy>/bridged-5k` | A connected input produces a tree with 4,999 links. |

Sorting the original links by weight and joining previously separate components
gives a forest weight of 141,186.34276481258. The connected fixture adds a
chain through every vertex. Its links cost 101 each, above every original
weight. A minimum spanning tree therefore adds exactly 86 such links to a
minimum forest. Fixture construction and result checks run outside the timer.

### Isomorphism search

Run the candidate search cases with this filter.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Isomorphism/.*'
```

The `parallel` cases match 1,024 edges between two vertices. Compare the
aligned labels with a swap of the first two, a rotation by one, and a
seeded shuffle. In `reassign`, the first edge accepts either of the first
two partners. The second needs the first partner, so a successful search
must undo the first choice. Each case checks that a mapping exists.

VF2 compares a graph with itself at 256 and 2,048 vertices. All vertices
have the same degree. A vertex predicate keeps the search active even
when vertex-list order already gives a structural match. Compare isolated
vertices with a directed cycle to see the cost of checking neighbors.
The `wl` and `enhanced` cases run the same 2,048-vertex cycle through
Weisfeiler–Lehman and its enhanced variant.

The `backtrack` case uses isolated vertices. The penultimate vertex may
take either remaining target, but the last vertex needs the penultimate
target. The search must undo its first choice and swap the final pair.
After timing, each case checks every mapped vertex and counts predicate
calls. The expected count of one per vertex plus two for backtracking
describes the workload under the current search order. Revisit this
check if candidate ordering changes.

### DAG label propagation

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Propagation/.*'
```

Each pass computes the maximum number of edges leading to each vertex. The path has
16,384 vertices and the chain of 4,096 diamonds has two choices per layer. Both fixtures
supply their topological order before timing begins.

`Indexed` starts with a zeroed caller-owned map. `Dictionary` includes creating and
seeding the returned dictionary. Compare each workload with itself across revisions.
The final depths of 16,383 and 8,192 are checked after timing. The
[operation counts](../Verification/Overview.md#deterministic-work-bounds) cover row
reads and updates independently of machine speed.

### Reverse Cuthill–McKee on hubs

Both trees have 4,096 vertices and 4,095 edges. In `hubs=1`, the center of
a star has 4,095 neighbors of equal degree. In `hubs=1024`, each hub in a
chain has three leaves. The next hub appears before those leaves in the
outgoing edges, so the traversal must move the leaves ahead of it while
preserving their insertion order.

Compare elapsed time and allocation counts for each tree across revisions.
The benchmark times one ordering and checks the full vertex sequence after
measurement.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Ordering/ReverseCuthillMcKee/hubs=.*'
```

### Filtered incidence rows

Each sample checks whether a fresh edge filter exposes both incidences, then
sums the incoming degrees. The 8,192 loops contribute 16,384 incidences.
Widths of 8 and 128 loops per vertex vary the number of rows while keeping
the total work in edges fixed.

Compare `direct` with `nested` to see the cost of ordering and filtering
the underlying rows. Both run inside a Swift task. Compare each with its
`-cancellable` variant to measure the cost of enabling cancellation when
the task runs to completion.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'FilteredRows/.*'
```

### GraphML import

`Serialization/GraphML/.*` reads a cycle of 1,024 vertices with alternating
node and edge overrides. Compare zero and 128 unused key declarations
within each mode. Structure reads ignore properties. The nodes and edges modes
restore one integer only on the selected domain. The properties mode restores
it on both. Setup generates the XML before timing,
and the benchmark checks every endpoint and property afterward.

### Product rows

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'ProductRows/.*'
```

Each factor has 64 outgoing edges at the center of a star. The tensor
product emits 4,096 pairs. The strong product emits another 128 moves
that change only one coordinate. The streamed variants return single-pass
iterators over the same stars. These exercise buffering and replay, while
the array variants can revisit the original rows. In the mixed cases,
`64-streamed-left` and `64-streamed-right` identify which factor is
single-pass. Compare both directions because the tensor product restarts
the right row for each left move. Compare these with
`Tensor/64-removed`, where none of the right edges has a destination.
That scan can stop after one left move and a single pass over the right row.
Each benchmark checks the sum of both destination coordinates.

To compare compiler work for the same mixed rows, add `--products` to the
compilation benchmark. The client shares the star factors above and checks
both factor orders for both products. Compare client frontend instructions
alongside the runtime measurements before changing iterator inlining.

```sh
python3 Benchmarks/Compilation/measure.py -c release --products --build-stats --output products.json /path/to/baseline .
```

### Endpoint lookup with string keys

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'StringKeyLookup/.*'
```

Each of 1,024 vertices has one edge to the next vertex in a ring. The
keys are 8 or 256 ASCII characters long. Compare the first lookup after
traversal with a repeated lookup on the same row. The reversed view
uses the incoming row and swaps the query endpoints.

Only the lookups are timed. The checks verify each edge by position,
one row read per vertex and one endpoint read per edge across warmup
and measurement.

### Filtered endpoint lookup

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'FilteredLookup/.*'
```

Each sample prepares 1,024 independent rows of width 8 or 64 rows of
width 128. Each graph supplies one single-pass iterator and hides edge zero.
The timer covers one operation per graph. Divide the batch time by the
number of rows to compare per-query costs across widths.

Every shape measures a fresh lookup for the final edge (`last`) and an
absent destination (`miss`). In `direct` each edge has a distinct destination.
In `parallel` all but the final edge share a destination. In `interleaved`
those edges cycle through three destinations.

The `sorted` input presents the distinct edges in reverse order. The view
sorts them before filtering. Compare these cases at the same width:

| Case | Work before timing | Timed operation |
| --- | --- | --- |
| `first` | Fresh cache | Find the first visible edge |
| `last` | Fresh cache | Find the last edge |
| `traversal` | Fresh cache | Count all visible outgoing edges |
| `after-traversal` | Traverse the row | Find the last edge for the first time |
| `repeated` | Find the last edge | Repeat the same lookup |
| `advancing` | Traverse the row | Look up each visible destination in order |

The `advancing` case extends the cached prefix one endpoint at a time.
Compare its allocations with `after-traversal`, which reaches the same
last edge in a single lookup. Both start with a materialized row.
The longer sequence also scans earlier positions on each query.

After timing, each sample checks every answer, the first visible edge
for its destination, the complete outgoing order and exactly one source read.

### Bipartite matching layers

Use `--filter 'Matching/Layers/.*'` to measure wall time and allocations
for eight Hopcroft–Karp cases. The size in each name is the number of
vertices on **each** side. Graph construction, indexed partner map setup
and checks of the returned partners run outside measurement.

- `isolates` and `pairs` give each of 1,200 workers zero or one eligible job.
- `distinctFirst` and `sharedFirst` use the same complete 144 × 144 graph.
  Rotating each row gives every worker a different first choice. Identical
  rows make later workers search past already matched jobs. Either case
  accepts any perfect matching with reciprocal partners.
- `reroute` gives each worker the corresponding job and the next one.
  The last worker can take only the first job, forcing every earlier worker
  to move. `observedReroute` checks that the longest augmenting path
  contains 2,399 edges.
- The `-indexed` variants of `distinctFirst` and `reroute` write partners
  to an indexed property map and run the same checks as the result API.

### Ordered endpoint lookup

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'OrderedLookup/.*'
```

Each row starts in reverse order. The graph sorts the edges and keeps every
one, including edge zero. Compare `after-traversal` with `repeated` to see
how much the first scan costs when the row is already sorted. Both queries
ask for the final destination. Each batch covers 8,192 edges across 1,024
rows of width 8, 64 rows of width 128 or one row of width 8,192.

The two smaller widths also measure `advancing`. Looking up every
destination in order scans a quadratic number of positions, so the widest
row only measures single queries. After timing, each sample checks the
answers, the first edge, the complete order and one read of the source.

### Storage controls

`Storage/Hub/.*` measures a single vertex removal or bipartite partition
move. A star touches a different neighbor per edge. Parallel edges touch
one neighbor. Both alternate direction and leave a separate path intact,
so rebuilding the index must visit distinct surviving rows. Compare 511
and 512 incident edges with equal numbers of survivors, then hold the
incident count at 512 and increase the survivors to 513. Check allocations
alongside time. Construction and checks of survivor order and incidence
run outside the measurement.

`PropertyMap/Predecessors/.*` appends 8,192 source vertices to a
`DictionaryPropertyMap` with either one destination or 256 destinations.
Compare the same row count across revisions. The single destination makes
copying a growing array on every append particularly costly. Each sample
checks the order of every row after measurement.

`Storage/Degree/.*` times 300 degree queries on 16,384 live edges. The hub
case alternates between vertices of degree 8,193 and one. The sparse case
alternates between two vertices of degree one, and the absent case queries
two missing vertices. Compare allocations as well as time to detect
temporary edge collections. Setup and the final degree check are untimed.

At 1,000 vertices, `Storage/` compares ordered and CSR edge storage with and
without `IndexedEdgeStorage`. Each backend gets the same seeded weighted edges.
Uncached ordered storage scans the edge list per incidence query, so the
10,000-vertex group includes only the indexed variants. Discard historical
`Ordered-bare/10k-d8` readings. That fixture used the cache.

`BulkLabels` loads 65,536 unweighted edges into COO storage. One input repeats
64 labels and the other uses 65,536 distinct labels. Compare the same input
across revisions to measure the cost of indexing labels during construction.

BFS and Dijkstra exclude graph setup and teardown. New names such as
`Storage/BFS/Ordered+CacheInOut/n=10000,d=8` keep those timings separate
from older samples that included teardown. The degree parameter counts both
ends of each attempted edge. `Insert` creates all vertices and adds
weighted edges individually. `Bulk` calls `addEdges(providing:edges:)` on
prepared input and includes label deduplication. It creates only the vertices
referenced by edges. Compare backends within the same workload.

### DOT export

`Serialization/DOT/.*` exports the same directed path of 8,192 vertices
with plain ASCII names, negative decimals or quoted Unicode names.
Compare time and allocation counts for each case across revisions.
The fixture builds the graph and expected text outside the measurement
and checks every output byte afterward.

### Complement queries

`Complement/` compares a directed path on 8 or 128 vertices across an array,
a closure returning that array, a provider returning a fresh single-pass
iterator, and an adjacency matrix. The first three use the same constant-time
endpoint lookup. The two array cases show how returning a stored array
directly or through a closure affects the cost of each query.

The first missing edge goes from vertex 0 to vertex 2. A full scan visits
(n − 1)² edges after excluding self-pairs and the n − 1 path edges.

Each query creates a new edge iterator. To keep short measurements above
timer resolution, `first` and the 8-vertex `all` cases run 1,000 queries per
sample. The 128-vertex `all` cases run one. The raw CI exports report totals
for each sample, so divide the batched times and allocations by 1,000 for
per-query figures.

```bash
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Complement/.*'
```

### DOT input

`Serialization/DOT/read-path-depth-.*` reads a path of 2,048 edges
with node and edge defaults. Compare the top-level path with the same
statements inside 256 anonymous subgraphs. The measurement includes
parsing and graph construction. Setup generates the text beforehand,
and the benchmark checks the endpoints in order afterward.

### Dijkstra memoization

```sh
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter '.*DijkstraMemoization.*'
```

Each sample answers **eight distance queries** on the same seeded 1,000-vertex
graph. For each of four destinations, the queries alternate between two
sources. The property map caches a complete single-source result per source,
so a new destination can reuse an earlier search.

| Case | Cache at the start of each sample | Timed Dijkstra runs | Cache hits |
|------|-----------------------------------|---------------------|------------|
| `uncached` | No cache | 8 | 0 |
| `cold` | Empty, unbounded | 2 | 6 |
| `warm` | Both sources cached | 0 | 8 |
| `lru-1` | Empty, holds one source | 8 | 0 |

Timing excludes graph construction, cache creation and warm-cache priming.
Compare `cold` with `uncached` for the cost of the whole batch including the
first two searches. The `warm` case measures lookups only. With `lru-1`,
each switch evicts the source needed next.

### Louvain community detection

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'Communities/Louvain/.*'
```

These undirected graphs have 4,096 vertices except for the complete graph,
which has 320. Compare the isolates with the hub to measure the cost of
returning many singleton communities versus one large group. The path and
the ring with eight parallel links per step both produce groups of 64
consecutive vertices. They form as pairs that join again and again, which
measures moving whole communities. The complete graph exercises dense rows.

Three cases use the same 512 disjoint cliques of eight vertices. Compare
`cliques` with `weightedCliques` to measure weighted scoring at unit strength
and with `observedCliques` to measure counting vertex moves. Each clique
forms one community, so the expected modularity is 1 − 1/512.

Wall time and allocation counts cover detection and result construction.
Fixture setup and checks of modularity, ordered groups, the membership index
and the observed move count run outside the measured interval.

### A* outgoing rows

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'ShortestPath/AStar/rows/.*'
```

Compare wall time and allocation counts for each case across revisions.
Both variants run inside a task. The cancellable variant checks for
cancellation throughout the search. The task runs to completion.

All edges cost one and the heuristic is zero. The chain has 4,096 steps.
The fan adds direct edges from the source to every intermediate vertex,
so the unique shortest route takes two steps. The dense graph has 192
steps and edges from each nonterminal vertex to every earlier vertex.
This increases the number of edges scanned while preserving the route.
Graph construction and checks of the vertex sequence and edge count run
outside the measured interval.

### IDA* search contours

```sh
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'ShortestPath/IDAStar/.*'
```

Each query follows a directed chain with a zero heuristic. The 128 zero-cost
edges fit in one search contour. The 32 unit-cost edges require 33 contours
as the cost limit rises from zero to 32. Compare each plain query with its
cancellation-enabled counterpart on the same chain. No task requests
cancellation. Timing includes path reconstruction and excludes chain construction
and checks on the returned vertices and edge count.

### All-pairs graph shapes

Compare Floyd–Warshall and Johnson on the same six directed graphs.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'AllPairs/Shape/.*'
```

The forward and reverse chains have 224 vertices and the same number of reachable
pairs. Reversing the edges changes when intermediate vertices become useful in
Floyd–Warshall. Compare these chains with 28 disjoint eight-vertex cycles and an
edgeless graph to see the effect of short or empty rows. The complete graph uses
96 vertices and has no self-loops.

The parallel chain reads edge weights from a property. Each step offers eight
edges with costs descending from eight to one, so Johnson must handle outdated
queue entries. The other graphs use a uniform cost of one.

Wall time and allocation counts cover table construction. Fixture setup and
checks of every distance and predecessor against the graph shape run outside
the measured interval.

### All-pairs cancellation overhead

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'AllPairs/Cancellation/.*'
```

Compare `ordinary` and `cancellable` within each algorithm. Both run in a
task that completes normally. The difference measures the overhead of
enabling cancellation, including the graph view and polling during the
search. The cancellation scope opens before timing starts.

Floyd–Warshall and Johnson use the same directed ring of 128 vertices.
Each vertex has unit-cost edges to its next eight neighbors. Timing covers
the all-pairs query. Afterward, each case checks all 16,384 distances
against the forward separation around the ring divided by eight and
rounded up.

### Building all-pairs tables with repeated BFS

`graph.shortestPathsForAllPairs(repeating: .bfs())` builds the complete table.
For consumers that stop early, the `Results/Rows` and `Results/PathRows` cases
measure `lazy.shortestDistancesForAllPairs(repeating:)` and `lazy.shortestPathsForAllPairs(repeating:)` on the same query.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'AllPairs/RepeatedBFS/.*'
```

Each graph has 128 vertices and 128 directed edges. The cycle length
determines how many destinations a search reaches, including its source.

| Cycle length | Cycles | Reachable pairs | Unreachable pairs |
| ---: | ---: | ---: | ---: |
| 1 | 128 | 128 | 16,256 |
| 8 | 16 | 1,024 | 15,360 |
| 128 | 1 | 16,384 | 0 |

Timing covers all 128 searches and storage of distances and predecessors.
The self-loop case spends little time traversing edges and exercises the
work of filling unreachable entries. The single cycle requires a full
traversal from every source. After timing, each case checks every distance
and reconstructs a longest shortest path from each source.

### Distance rows on snapshots

Each vertex links to the next one or eight vertices, stopping at the end of
the graph. The snapshot and topological order are prepared before timing.
`BFSFirst` and `BFSFirstFiltered` read one row on 2,048 vertices. The filter
keeps every edge so both searches reach the same vertices. Compare their
allocation counts and timings to see the cost of the lazy filter. BFS,
Dijkstra and signed DAG distances read every row on 96 vertices and check
the total of 4,656 reachable pairs.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'SnapshotRows/.*'
```

## Minimum-cost flow by demand

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --filter 'MinCostFlow/Demand/.*'
```

Compare wall time and allocations as the same network fills up. The 300
workers each have one job. Each three-edge route carries one unit and costs
between 1 and 300, with each cost used exactly once. Sending the cheapest
`k` units costs `k * (k + 1) / 2`.

| Case | Demand | What it measures |
| --- | ---: | --- |
| `zero` | 0 | Residual network and result setup without a path search |
| `single` | 1 | First search and augmentation |
| `half` | 150 | Repeated searches with capacity remaining |
| `exact` | 300 | Stop as soon as the last unit is delivered |
| `maximum` | Unspecified | One more search to prove no path remains |
| `unmet` | 301 | Same delivered flow with an infeasible demand |
| `isolates` | Unspecified | Same routes as `maximum`, with 10,000 vertices in total |

In `reroute` and `observedReroute`, each pair of workers shares a job.
The first worker can take it for 1 or take a second job for 2. The second
worker can only take the shared job for 2. Filling both jobs costs 4 and
requires undoing the first assignment. The observed case counts all 150
augmentations that use a backward arc.

Timing includes the solve and any observation. Input construction and
checks of feasibility, total flow, cost and every edge flow run outside it.

## Lazy algorithm results

The `Results/Weak` and `Results/Tarjan` cases compare `graph.connectedComponents(using: .dfs())`
and `graph.stronglyConnectedComponents(using: .tarjan())` with `lazy.connectedComponents()` and
`lazy.stronglyConnectedComponents()` respectively. The Tarjan case selects the strategy explicitly
so a graph with incoming edges runs the same algorithm in both measurements.

Most `Results/` cases measure the same fixtures three ways. `eager` uses the existing
collection API, `firstTwo` requests a prefix and `collect` materializes the full
sequence. Each iteration starts fresh. Graph construction and saved predecessor
setup are excluded. Searching, building indexes, sorting edges and reconstructing
the requested routes are timed. For Yen, compare `k-2` with `prefix-2`, and
`k-16` with `prefix-16`. Both calls already have the same limit.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --time-units microseconds --filter 'Results/.*'
```

- `DFSPaths` counts the edges in the first two or all 1,024 simple routes
  through ten diamonds. The iterator backtracks through shared vertices
  without retaining the returned paths.
- `FirstPath` reconstructs a single 4,096-edge route across 2,048 diamonds.
  Compare rows that save one incoming edge per vertex with rows that keep every
  tie. Both fixtures check the route length before timing it.
- Twelve diamond branches yield 4,096 shortest paths. `SavedTies` starts with
  predecessor edges, while `Ties` includes the BFS search.
- The component cases use 1,024 separate four-vertex cycles. The complete
  multipartite graph has seven parts of three vertices, giving 2,187 maximal cliques.
- The row cases run BFS on a directed ring, once per requested source.
- The DAG and spanning tree cases use the seeded fixtures from the existing suite.
  The eager tree call also builds membership metadata. A prefix of ready generations
  cannot establish that the entire graph is acyclic.


## Vertex partitions and quotient graphs

Run the eight cases with `--filter 'Partitions/.*'`. Each reports wall
time and allocation count for 10,000 vertices.

- `Index` builds the reverse index for one group, 100 equal contiguous
  groups or 10,000 singleton groups. The member arrays already exist.
- `Reduce` reuses each partition on a directed ring with two edges per
  step. One group discards every edge. With multiple groups, each group
  contributes exactly two edges to the next group, reduced to one count.
- `Collect` assigns successive vertices cyclically to two or 100 groups.
  All 20,000 edges cross groups. Each output edge retains either 10,000
  or 200 original descriptors, exercising repeated appends.

Graph construction and result checks run outside measurement. The checks
cover reverse membership, quotient counts and original incidence order.

## Counting minimum-hop routes

`Traversal/ShortestPathCount` compares a 4,000-edge chain with a graph
where 3,999 intermediate vertices each have two parallel edges to the goal.
Both use the default integer count. Each benchmark checks the expected
answer before timing the query. The chain has one route and the wide graph
has 7,998.

## Bounded memoization

```sh
swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Memoization/.*'
```

`Memoization/Binary/left-.*` reads the cached left edge of a lazy binary tree
8,192 times. The unbounded and 128-entry cases use the same 128 vertices.
The single-entry case repeatedly reads the root. Setup loads each pair of
positions before timing. The checksum verifies the child destinations.

Each sample visits 8,192 keys at capacity 1, 16 or 4,096. The property map
and outgoing graph cases make one request per key. `Memoization/PairedRows`
reads the outgoing and incoming rows of each vertex, for 16,384 requests.
Setup warms both directions. Each row contains one edge, and the two
directions have separate checksums.

A hit cycle visits every resident key in a fixed permutation and then in
ascending order. A replacement cycle visits a disjoint range and then the
original range. In the paired case, the first read evicts one vertex and
the second fills its other direction without another eviction. Both cycles
restore the starting keys and their order of last use. Setup and checksum
verification run outside the timed interval.

## Derived adjacency

`Memoization/Adjacency` starts with an empty unbounded cache. The nested
cases add an inner cache that holds just one vertex. Each sample visits
128 vertices in order, first asking for neighbors and then repeating the
same requests or reading the out-degrees. The second pass starts after
the inner cache has evicted every row except the last.

Rows have 4 or 256 outgoing edges to four destinations. A repeatable
edge provider lets both passes finish even when a cache reads a row
twice. Setup and result checks run outside the timed interval.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Memoization/Adjacency/.*'
```

## Memoized rows

`Memoization/Rows` uses rings of 8 and 512 vertices with two parallel edges
and a loop at each vertex. The unbounded and sorted hit cases read 8,192
cached degrees. The sorted fill case starts with an empty cache and reads
each row once. The filtered count case applies a new filter to the warm
selection and checks how many directed edges remain.

The sorted selection removes three reverse incidences, leaving 6V − 3
directed edges. Removing the six incidences from another source leaves
6V − 9. Each sample checks its result outside the timed interval.

### Listing a memoized selection

`Memoization/Selection` compares one cache with two nested caches on an
induced subgraph. Each sample starts with 16 fresh graphs, each with 32
or 8,192 parallel edges from vertex 0 to vertex 1. The timer covers one
request per graph. Compare `first` across widths to spot a prefix request
that starts reading the full row. Use `count` to measure a complete scan.

After timing, each sample checks the answer and reads the underlying
iterator once. After a first-edge request the next edge must be edge 1.
After a count the iterator must be exhausted.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark --benchmark-build-configuration release --filter 'Memoization/Selection/.*'
```

## Baselines and regression detection

Save local baselines with the same compiler, build configuration and machine.

```sh
export SWIFT_DETERMINISTIC_HASHING=1
swift package --package-path Benchmarks --allow-writing-to-package-directory benchmark baseline update before --benchmark-build-configuration release
# After changing the library, save the second measurement.
swift package --package-path Benchmarks --allow-writing-to-package-directory benchmark baseline update after --benchmark-build-configuration release
swift package --package-path Benchmarks benchmark baseline compare before after --format markdown
```

## CI integration

[Benchmarks](../.github/workflows/benchmarks.yml) saves a standalone baseline
on relevant pushes to main. Manual runs default to a
[release comparison](ReleaseComparison.md). Disable the comparison to record
a standalone baseline. Pull requests measure their merge into the base branch
and that branch without it, so an older branch isn't blamed for later work.
The cases are split across two Linux runners. Each runner builds both
revisions and measures them for its cases, so a comparison never crosses
machines. A final job combines both results into one report. Standalone
baselines and release comparisons use one Apple Silicon runner. Check the
architecture in `revisions.txt` before comparing measurements across runs.

Each checkout uses its own fixtures
with the head benchmark manifest and pins. The base keeps pins for dependencies
that the head removed. Give changed workloads distinct names
so reports can identify added and removed cases.

When the library and benchmark sources, package manifests and prepared
benchmark lockfiles match, the report labels the comparison a control run.
It still measures both revisions and repeats flagged cases. These runs show
how much timings can vary even when the code is unchanged.

Each benchmark inherits a 10% relative threshold on median wall time.
CI collects wall time, CPU time, allocation count, peak resident memory and
throughput on both revisions. Only shared names with a median **more than
10% slower** trigger a repeat. The repeat measures head first, then base.
SwiftPM builds both revisions at once before the first measurement. Every
pass then launches the same Release executables in fresh processes through
that revision’s BenchmarkTool, without invoking SwiftPM again.
The summary counts both directions on the first pass. Each shared case has
equal weight in the median change and median absolute change. Allocation
counts are compared separately and missing counts are marked unavailable.

### Checking a repeated slowdown

Full-suite runs can measure the same case minutes apart. For each case
that crosses the threshold twice, the reporter runs the two release
executables back to back in fresh processes. It collects eight pairs,
alternating which revision goes first. The paired change is the median
of eight head-to-base percentage changes. The initial runs select cases
and do not count toward the eight pairs.

The reporter flags a potential regression when at least seven pairs exceed
10%. This is an advisory rule. Confirm suspected regressions on a quiet
machine. In a control run, the same evidence measures variability and
cannot identify a library change.

Pairing starts with cases where the head’s 25th percentile exceeded the
base’s 75th percentile by more than 10% on both passes with at least four
observations per run. After ten minutes on a runner, the reporter finishes the
current case and marks that runner’s remaining cases unverified. The table shows up to 15
cases. A failed build, missing wall-time quartiles or an incomplete
measurement fails the job.

Download `benchmark-results` from the workflow for the combined `report.json`
with all wall-clock medians in nanoseconds. Pull requests keep each runner's
native JSON baseline, CSV percentiles and revision IDs in `benchmark-shard-*`. For each revision, the report also records median
CPU nanoseconds, peak resident bytes and allocation counts. Missing metrics
appear as `null`. The report retains the initial and repeated slowdowns
(`flagged` and `reproduced`), the subset passing the quartile check
(`separated`), first-pass speedups beyond 10% (`faster`) and changed median
allocation counts as base/head pairs (`allocation_changes`).

The reverse-order repeat uses the same fields as the initial measurement
with a `repeat_` prefix, such as `repeat_head_cpu_ns`. For each case measured
in fresh pairs, `pairs_ns`, `pairs_cpu_ns`, `pairs_peak_bytes` and
`pairs_allocations` list eight pairs in round order. Each pair is
`[base, head]` even when the head ran first. For example, `[0, null]`
means zero allocations on the base and an unavailable count on the head.
Only wall time determines which cases cross the threshold.

The `consistent` list includes cases meeting the seven-pair
rule, including controls. Only comparisons with different inputs can
populate `regressions`.
Compare like-for-like runs before attributing a
change to the library. GitHub comments link to the full artifact.

Run the reporter tests with `python3 -B -m unittest discover -s .github/benchmarks`.
To reproduce the baseline job locally, run
`python3 -B .github/benchmarks/report.py --head . --output /tmp/graphs-results`.
For a comparison, use a disposable base checkout. The first command rewrites
its benchmark manifest and lockfile.

```sh
python3 -B .github/benchmarks/prepare_base.py /path/to/base/Benchmarks Benchmarks
python3 -B .github/benchmarks/report.py --head . --base /path/to/base --output /tmp/graphs-results
```

## Adding a benchmark

1. Pick (or create) a file in `GraphsBenchmarks/` named after the
   algorithm family.
2. Add a registration function `func registerFooBenchmarks() { … }` that
   calls `Benchmark("Family/Algorithm/shape") { benchmark in … }`.
3. Call it from `Benchmarks.swift`'s `let benchmarks = { … }` closure.
4. Build reusable fixtures in the benchmark's `setup` closure. Registration runs
   in every benchmark process, so retaining graphs there can inflate peak
   memory for unrelated cases. Prepare mutable per-sample state before
   `benchmark.startMeasurement()` and stop before verification or teardown.
5. Use seeded input (see `SplitMix64` in `Fixtures.swift`) and check expected
   results outside the timed interval.
