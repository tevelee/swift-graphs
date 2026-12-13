# Algorithm reuse benchmarks

## What changed

- Topological sort and the first pass of Kosaraju share DFS finish order. The first back edge identifies a cycle on the active path. Each discovered child has one tree edge. A later edge to a finished descendant is a forward edge. Sorting now follows the standard DFS adjacency order, so independent vertices can change places.
- A weak incidence view preserves original edge descriptors on reverse visits. DFS bipartite checking uses discovery depth for colors and stops at the first conflict. Unobserved BFS uses the existing indexed bipartition. Observed BFS retains the original edges for callbacks. Component lists and caller-owned labels share one traversal.
- Cycle detection uses the same union by size and path compression as disjoint sets and spanning trees. The root reported after unequal merges may differ from the former union by rank. Directed graphs still need DFS to confirm a candidate cycle.
- The unweighted distance BFS supports both first discoveries and all edges between successive levels. Closeness sums first discoveries. Brandes counts parallel shortest predecessors separately. Reusing the distance map across sources avoids repeated allocation.
- BFS, DFS and weighted results project one predecessor walk into vertices, edges or pairs. Direct Bellman–Ford uses the same validated path construction as its strategy. Destination-specific A* binds the heuristic and delegates to the existing goal search.

## Measurements

Median wall time in milliseconds on an Apple M4 Pro, macOS 27.0.1, Apple Swift 6.3.3. Both release executables used the same benchmark sources, fixtures and deterministic hashing. The baseline uses the library at `94ba18b6`. The two executables ran sequentially. Negative changes mean less time. Small deltas can reflect run-to-run variation. Kahn and Tarjan SCC are unchanged controls.

| Benchmark | Before (ms) | After (ms) | Change |
| --- | ---: | ---: | ---: |
| `Centrality/Betweenness/sparse-500-d8` | 244.187 | 225.706 | -7.6% |
| `Centrality/Closeness/sparse-500-d8` | 84.345 | 84.935 | +0.7% |
| `Connectivity/ConnectedComponents/undirected-10k-d8` | 39.158 | 33.391 | -14.7% |
| `Connectivity/SCC/Kosaraju/sparse-10k-d8` | 18.448 | 18.678 | +1.2% |
| `Connectivity/SCC/Tarjan/sparse-10k-d8` | 10.396 | 10.478 | +0.8% |
| `Distance/BFS/corridor-16000` | 1.787 | 1.841 | +3.0% |
| `Frontier/Bipartite/star-16000` | 8.888 | 5.800 | -34.7% |
| `Frontier/BipartiteDFS/star-16000` | 65.044 | 21.414 | -67.1% |
| `Frontier/UnionFind/star-16000` | 4.903 | 2.218 | -54.8% |
| `Reconstruction/BFS/corridor-16000` | 1.671 | 1.552 | -7.1% |
| `Reconstruction/BFSVertices/corridor-16000` | 1.719 | 1.368 | -20.4% |
| `ShortestPath/BellmanFord/single-pair-500` | 6.222 | 6.230 | +0.1% |
| `ShortestPath/BellmanFord/sparse-500-d8` | 6.242 | 6.214 | -0.4% |
| `ShortestPath/SPFA/sparse-1k-d8` | 3.082 | 3.052 | -1.0% |
| `TopologicalSort/DFS/DAG-10k-d8` | 38.207 | 9.560 | -75.0% |
| `TopologicalSort/Kahn/DAG-10k-d8` | 15.000 | 14.737 | -1.8% |
| `Traversal/DFS/sparse-10k-d8` | 18.137 | 16.941 | -6.6% |

The largest increase in this run was 3.0% for the point-to-point BFS distance. Four isolated repeats, alternating which binary ran first, measured +2.2%, −2.8%, +0.4% and +1.2%. The median of those four medians was 1.784 ms before and 1.798 ms after (+0.8%).

## Reproducing the comparison

Run the following command at the benchmark-only commit `f0d5f5e0` and again with the refactors. The release build worked on Swift 6.3.3. See the [benchmark guide](README.md) for the Swift 6.2 workaround.

```sh
SWIFT_DETERMINISTIC_HASHING=1 swift package --package-path Benchmarks benchmark \
  --benchmark-build-configuration release --time-units microseconds \
  --filter '.*(TopologicalSort/|Connectivity/(ConnectedComponents|SCC)|Centrality/(Closeness|Betweenness)|Frontier/(Bipartite.*|UnionFind)/star-16000|Reconstruction/BFS.*/corridor-16000|Distance/BFS/corridor-16000|Traversal/DFS/sparse-10k|ShortestPath/(BellmanFord|SPFA)/).*'
```

## Where separate implementations still serve a purpose

Sparse property maps store optional visit states. Dictionary property maps supply defaults for counters and dependency sums. The public result dictionaries and persistent search snapshots retain their existing storage. The shortest predecessor lists in Brandes use native dictionary array appends to avoid copying a growing list on every tied edge.

Tarjan tracks low links and membership on a component stack even after a DFS frame finishes. All-paths searches allow a vertex to be revisited on another branch. Neither can use a simple global visited set as its complete state. Residual searches operate on changing capacities and reverse arcs. These loops remain specialized.

The point-to-point and predicate shortest-path strategies already share an equality adapter. Backtracking Dijkstra intentionally skips expansion of an explicit target, while a predicate can match additional vertices at the same cost through zero-weight edges. Both forms share the relaxation loop.

## Second pass on coloring, vertex ordering and DAG routes

The second comparison starts at `610c39a4`. Its library matches the first pass at `db004247`. Both release binaries ran with the same seeded fixtures and deterministic hashing on the machine described above. DFS sorting is unchanged.

| Benchmark | Before (ms) | After (ms) | Change |
| --- | ---: | ---: | ---: |
| `Coloring/DSatur/undirected-2k-d12` | 9,177.347 | 7.078 | -99.9% |
| `Coloring/Greedy/undirected-2k-d12` | 7.021 | 7.000 | -0.3% |
| `Coloring/Sequential/undirected-2k-d12` | 536.871 | 23.855 | -95.6% |
| `Coloring/SequentialRCM/undirected-2k-d12` | 36.274 | 29.180 | -19.6% |
| `Coloring/SmallestLast/undirected-2k-d12` | 142.737 | 5.001 | -96.5% |
| `Coloring/WelshPowell/undirected-2k-d12` | 16.155 | 8.106 | -49.8% |
| `TopologicalSort/DFS/DAG-10k-d8` | 9.593 | 10.019 | +4.4% |
| `TopologicalSort/Kahn/DAG-10k-d8` | 14.664 | 13.992 | -4.6% |
| `TopologicalSort/LongestPath/DAG-10k-d8` | 35.946 | 38.928 | +8.3% |
| `TopologicalSort/PathCount/DAG-10k-d8` | 26.444 | 26.477 | +0.1% |

The original DSatur exceeded the three-second measurement budget in a single iteration. The table shows that single sample after two warm-ups. A separate baseline run took 9.08 seconds. The new implementation collects 100 samples within the budget.

- DSatur updates the set of forbidden colors only when a neighbor gains a color. It shares a priority queue and stable vertex-order tie break with smallest-last ordering. Older entries can stay in the queue until popped. This trades O(V + E) auxiliary space for avoiding repeated scans of all vertices. The fixtures are sparse.
- Sequential coloring applies greedy first-fit to the requested ordering. The sequential benchmarks use smallest-last and reverse Cuthill–McKee (RCM) respectively. All four strategies write directly to caller-owned maps, so assignment observers can read the newly written color. Welsh–Powell creates another color only if an uncolored vertex remains.
- Route counting and longest paths share reachability and Kahn ordering on the relevant subgraph. Kahn uses an orbit of remaining predecessors to extract a cycle. Route counts use property-map tabulation in reverse order. Summing suffixes can change rounding for floating-point counts.

An isolated repeat measured 38.044 → 35.848 ms for LongestPath and 26.608 → 25.510 ms for PathCount.

To reproduce this pass, run the command above with `--filter '.*(TopologicalSort/|Coloring/).*'` at `610c39a4` and at the end of the second pass.
