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

> [!IMPORTANT]
> On the current Swift 6.2 toolchain you **must** pass
> `--benchmark-build-configuration debug`. Release mode hits multiple
> SIL-optimiser crashes (`SIL verification failed: result of
> struct_element_addr does not match type of field` in
> `BoundsCheckOpts`) when specialising stored closure-typed fields
> across several library types (`Dijkstra.makeIterator`,
> `BidirectionalDijkstra.makePriorityQueue`, `Kahn`, …). The library
> itself compiles in release; the bug is triggered by how the
> benchmark targets specialise on `StorageBackedAdjacencyList<…>`. Remove the
> `--benchmark-build-configuration debug` flag once a newer toolchain
> fixes this.

From the repo root:

```sh
swift package --package-path Benchmarks benchmark --benchmark-build-configuration debug
swift package --package-path Benchmarks benchmark --benchmark-build-configuration debug --filter Dijkstra
swift package --package-path Benchmarks benchmark --benchmark-build-configuration debug --filter "Storage/"
swift package --package-path Benchmarks benchmark --benchmark-build-configuration debug list
```

Or from inside this directory:

```sh
cd Benchmarks
swift package benchmark --benchmark-build-configuration debug
swift package benchmark --benchmark-build-configuration debug --filter "ShortestPath/Dijkstra/sparse-1k"
```

Debug-mode numbers are absolute-lower-bound (no optimisation), but
relative deltas between commits remain meaningful — which is the
primary use-case for the suite.

## What's covered

The [algorithm reuse measurements](AlgorithmReuse.md) compare changes to DFS, BFS, disjoint sets, path reconstruction, coloring, vertex ordering and DAG routes in release builds on Swift 6.3.3.

Benchmarks are grouped by algorithm family. Names follow
`<Family>/<Algorithm>/<shape>-<size>-<density>`.

| File                    | Family                              | Algorithms                              |
|-------------------------|-------------------------------------|-----------------------------------------|
| `ShortestPath.swift`    | Single-source / single-pair         | Dijkstra, BidirectionalDijkstra, BellmanFord, SPFA |
| `DijkstraMemoization.swift` | Repeated distance queries | Uncached, cold, warm and capacity-one Dijkstra result maps |
| `AllPairs.swift`        | All-pairs shortest paths            | FloydWarshall, Johnson                  |
| `MinimumCostFlow.swift` | Minimum-cost assignments            | Successive Shortest Paths               |
| `Traversal.swift`       | BFS, DFS, visitor overhead          | BFS, DFS                                |
| `Connectivity.swift`    | (S)CC, articulation points          | DFS CC, Kosaraju, Tarjan, Tarjan AP, Eulerian cycle eligibility |
| `MST.swift`             | Minimum spanning tree               | Kruskal, Prim, Borůvka                  |
| `TopologicalSort.swift` | DAG ordering                        | Kahn, DFS, generations, reduction, path counts, longest paths |
| `Coloring.swift`        | Vertex coloring                     | Greedy, DSatur, Welsh–Powell, sequential, smallest-last ordering |
| `Centrality.swift`      | Centrality measures                 | Degree, PageRank, Betweenness, Closeness |
| `Storage.swift`         | Edge-storage backend comparison     | Dijkstra, BFS, insertion and bulk construction |

Sizes are deliberately conservative on the O(V·E) and O(V³) algorithms
(BellmanFord, Betweenness, FloydWarshall) so the full suite runs in
single-digit minutes.

### Storage controls

At 1,000 vertices, `Storage/` compares ordered and CSR edge storage with and
without `CacheInOutEdges`. Each backend gets the same seeded weighted edges.
Uncached ordered storage scans the edge list per incidence query, so the
10,000-vertex group includes only the indexed variants. Discard historical
`Ordered-bare/10k-d8` readings. That fixture used the cache.

BFS and Dijkstra exclude graph setup. `Insert` creates all vertices and adds
weighted edges individually. `Bulk` calls `addEdges(providing:edges:)` on
prepared input and includes label deduplication. It creates only the vertices
referenced by edges. Compare backends within the same workload.

### Dijkstra memoization

```sh
swift package --package-path Benchmarks benchmark --benchmark-build-configuration debug --filter '.*DijkstraMemoization.*'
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

## Lazy algorithm results

The `Results/` cases measure the same fixtures three ways. `eager` uses the existing
collection API, `firstTwo` requests a prefix and `collect` materializes the full
sequence. Each iteration starts fresh. Graph construction and saved predecessor
setup are excluded. Searching, building indexes, sorting edges and reconstructing
the requested routes are timed. For Yen, compare `k-2` with `prefix-2`, and
`k-16` with `prefix-16`. Both calls already have the same limit.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --time-units microseconds --filter 'Results/.*'
```

- Twelve diamond branches yield 4,096 shortest paths. `SavedTies` starts with
  predecessor edges, while `Ties` includes the BFS search.
- The component cases use 1,024 separate four-vertex cycles. The complete
  multipartite graph has seven parts of three vertices, giving 2,187 maximal cliques.
- The row cases run BFS on a directed ring, once per requested source.
- The DAG and spanning tree cases use the seeded fixtures from the existing suite.
  The eager tree call also builds membership metadata. A prefix of ready generations
  cannot establish that the entire graph is acyclic.


## Baselines and regression detection

`package-benchmark` is designed for tracking performance across commits.

```sh
# Save the current performance as a baseline named "main".
swift package --package-path Benchmarks benchmark baseline update main

# Switch branches, make changes, re-run. Compare against the saved baseline.
swift package --package-path Benchmarks benchmark baseline compare main

# Fail with a non-zero exit if any benchmark regressed beyond its threshold.
swift package --package-path Benchmarks benchmark baseline check main
```

See `swift package --package-path Benchmarks benchmark --help` for the
full surface (`list`, `read`, `thresholds`, etc.).

The default configuration (set in `Benchmarks.swift`) captures wall
clock, total CPU time, total malloc count, peak resident memory, and
throughput. Per-benchmark thresholds and metric overrides can be set
through the `Benchmark(configuration:)` initialiser — start with the
defaults and tighten as the project matures.

## CI integration

See the
[package-benchmark CI guide](https://swiftpackageindex.com/ordo-one/package-benchmark/documentation/benchmark/runningbenchmarks#GitHub-Actions)
for a GitHub Actions workflow that posts a PR comment with the
benchmark delta vs. `main`.

## Adding a benchmark

1. Pick (or create) a file in `GraphsBenchmarks/` named after the
   algorithm family.
2. Add a registration function `func registerFooBenchmarks() { … }` that
   calls `Benchmark("Family/Algorithm/shape") { benchmark in … }`.
3. Call it from `Benchmarks.swift`'s `let benchmarks = { … }` closure.
4. Always perform graph construction *before* `benchmark.startMeasurement()`
   so setup is not part of the timing.

## Notes

- Graph fixtures use SplitMix64 (see `Fixtures.swift`) so identical seeds
  yield identical graphs across machines of the same architecture.
  Cross-host comparisons therefore reflect real perf deltas, not RNG
  variance.
- The `swift-collections` dependency is pinned to `<1.4.0`. Newer
  releases tightened `OrderedCollections` re-export visibility from the
  `Collections` umbrella and break swift-graphs' strict-`@inlinable`
  build under Swift 6 language mode. Loosen once the library imports
  `OrderedCollections` directly.
