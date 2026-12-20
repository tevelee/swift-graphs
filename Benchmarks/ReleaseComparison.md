# Comparing stable releases

Run **Benchmarks** manually with **Compare the two latest stable releases**
enabled. The job selects the highest two published versions numerically,
ignoring drafts, prereleases and unrelated tags. A stable version tag push
instead compares that tag to the highest published version below it. A tag
can arrive before its release is published. Both tags must resolve to commits
in the selected revision's history. Neither mode publishes anything.

Both builds share a runner, benchmark harness and common dependency pins.
Each uses its own workloads. Review fixture changes before interpreting a
difference and use the exact revisions in the artifact to reproduce it.
For 0.10.0, which shipped without a benchmark lockfile, the preparation
script takes the base-only swift-algorithms 1.2.1 pin from the first checked-in
lockfile (f6070195). The resulting environment may differ from the dependencies
resolved by historical builds.

## 0.11.0 and 0.12.0

The [complete report](Baselines/0.11.0-0.12.0.json) compares 0.11.0
(c2f72520) with 0.12.0 (cbe4880d). Both used the same benchmark manifest
and pins on an Apple M4 Pro with Swift 6.3.3, release optimization,
deterministic hashing and jemalloc 5.3.0. The reporter at df2bdece9 recorded
150 shared cases, 154 additions and no removals. Among the shared cases,
median allocation counts rose in 26, fell in 64 and stayed the same in 60.

### Three cases to investigate

Of 28 workloads more than 10% slower on the first pass, 19 crossed that
threshold again in reverse order. We checked all 19 in eight fresh pairs
each, alternating which revision ran first. Three crossed the threshold
in at least seven pairs. The table gives the median of the eight wall-time
changes alongside the first-pass median allocation counts.

| Case | Paired change | Pairs over 10% | Allocations in 0.11.0 | Allocations in 0.12.0 |
| --- | ---: | ---: | ---: | ---: |
| `Coloring/SmallestLast/undirected-2k-d12` | +193.0% | 8/8 | 41 | 30,005 |
| `TopologicalSort/DFS/DAG-10k-d8` | +22.5% | 8/8 | 25 | 16,498 |
| `Results/Rows/128-ring/firstTwo` | +12.5% | 7/8 | 20 | 27 |

These three fixtures and measured calls stayed the same. The ring case
creates a fresh BFS distance-row sequence and collects just two rows per
iteration. It says little about the cost of computing every row.

Other Swift builds and tests shared the machine. For example, sparse BFS
on 50,000 vertices took 81.4% longer on the first pass and 31.4% longer
on the repeat, yet none of its eight fresh pairs crossed 10%. Recheck
individual cases on an idle machine before drawing conclusions. The report
covers the two published revisions only.

## 0.10.0 and 0.11.0

The [complete report](Baselines/0.10.0-0.11.0.json) compares 0.10.0
(ed3c1486) with 0.11.0 (c2f72520) on Apple Silicon using Swift 6.3.3,
release optimization, deterministic hashing and jemalloc. The reporter at
f83c2423 collected wall time, CPU time, allocation count and process peak
resident memory for all 81 earlier and 150 later workloads.

There were 74 shared names, 76 additions and 7 removals. The median wall
time change across shared cases was +1.4%. Six were more than 10% faster
on the first pass. All nine cases more than 10% slower repeated in reverse
order. Eight exceeded that threshold in at least seven fresh pairs.

### Interpreting the paired cases

The table shows first-pass wall medians and the changes on both screening
passes. Each fresh pair runs one case back to back with alternating order.
The paired change is the median of those eight individual changes.

| Case | Base (µs) | Head (µs) | Initial | Repeat | Paired change | Pairs over threshold |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `MST/Kruskal/undirected-5k-d8` | 5910.527 | 43483.135 | +635.7% | +640.8% | +639.3% | 8/8 |
| `MST/Boruvka/undirected-5k-d8` | 6139.903 | 41484.287 | +575.7% | +578.1% | +570.5% | 8/8 |
| `MST/Prim/undirected-5k-d8` | 4403.199 | 27967.487 | +535.2% | +542.9% | +544.3% | 8/8 |
| `Centrality/Betweenness/sparse-500-d8` | 150208.511 | 222691.327 | +48.3% | +49.2% | +50.1% | 8/8 |
| `Reconstruction/BFSVertices/corridor-4000` | 208.639 | 252.543 | +21.0% | +17.6% | +18.8% | 8/8 |
| `Reconstruction/BFSVertices/corridor-16000` | 935.423 | 1081.343 | +15.6% | +19.4% | +18.5% | 8/8 |
| `Coloring/SequentialRCM/undirected-2k-d12` | 19660.799 | 22102.015 | +12.4% | +19.2% | +17.7% | 8/8 |
| `Reconstruction/BFS/corridor-16000` | 967.679 | 1118.207 | +15.6% | +12.9% | +14.2% | 8/8 |
| `Traversal/BFS/corridor-1000/depth` | 289.023 | 318.463 | +10.2% | +11.2% | +8.7% | 1/8 |

The three MST timings cover different work despite identical benchmark names.
The seeded graph has 87 components. In 0.10.0 the query returns a selection
of links and covered vertices. In 0.11.0 it constructs a navigable forest
and returns `nil` for the whole-graph tree query. These figures cannot tell
you how much it costs to return a tree on a connected graph.

The report compares published revisions only. It also retains cases that
missed the paired threshold. For example, the BFS depth case repeated on
the screening passes but crossed 10% in only one fresh pair.

## Reproduce the comparison

From the repository root with [benchmark prerequisites](README.md) installed,
use disposable checkouts because preparation rewrites the older benchmark
manifest and pins. The reporter repeats only cases that cross the threshold.

```sh
older=0.11.0
newer=0.12.0
root=$(mktemp -d)
mkdir "$root/base" "$root/head"
git archive "$older" | tar -x -C "$root/base"
git archive "$newer" | tar -x -C "$root/head"
python3 -B .github/benchmarks/prepare_base.py "$root/base/Benchmarks" "$root/head/Benchmarks" "$older"
python3 -B .github/benchmarks/report.py --base "$root/base" --head "$root/head" \
  --output "$root/results"
echo "$root/results"
```

For the earlier comparison set `older=0.10.0` and `newer=0.11.0`.
Append one or more exact `--case` arguments to the reporter for a focused run,
such as `--case Centrality/Betweenness/sparse-500-d8`. A focused comparison
requires every named workload on both revisions.
