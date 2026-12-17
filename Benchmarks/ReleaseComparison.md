# Comparing stable releases

Run **Benchmarks** manually with **Compare the two latest stable releases**
enabled. The job selects the highest two published versions numerically,
ignoring drafts, prereleases and unrelated tags. A stable version tag push
instead compares that tag to the highest published version below it. A tag
can arrive before its release is published. Both tags must resolve to commits in the selected revision's history.
Neither mode publishes anything.

Both builds share a runner, benchmark harness and common dependency pins.
Each uses its own workloads. Review fixture changes before interpreting a
difference and use the exact revisions in the artifact to reproduce it.
For 0.10.0, which shipped without a benchmark lockfile, the preparation
script takes the base-only swift-algorithms 1.2.1 pin from the first checked-in
lockfile (f6070195). The resulting environment may differ from the dependencies
resolved by historical builds.

## Six shared workloads on 0.10.0 and 0.11.0

Local Apple Silicon, Swift 6.3.3, release optimization, deterministic hashing,
jemalloc. Each cell shows the first-pass median for 0.10.0 (ed3c1486) followed
by 0.11.0 (c2f72520). Peak resident memory covers the process.

| Workload | Wall (µs) | CPU (µs) | Allocations | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| PageRank sparse | 13,214 → 13,885 | 13,222 → 13,885 | 75,055 → 75,056 | 23.6 → 23.8 |
| BFS corridor | 309 → 336 | 310 → 337 | 14 → 14 | 16.2 → 16.3 |
| Bellman–Ford sparse | 4,153 → 4,354 | 4,155 → 4,354 | 99,583 → 99,583 | 17.9 → 18.0 |
| Dijkstra single pair | 5,792 → 7,741 | 5,792 → 7,750 | 60,166 → 60,165 | 31.0 → 30.8 |
| Dijkstra sparse | 1,538 → 1,757 | 1,542 → 1,763 | 21,894 → 21,894 | 18.6 → 18.7 |
| DFS previous | 1,240 → 1,231 | 1,241 → 1,232 | 7,149 → 7,149 | 17.1 → 18.3 |

Both Dijkstra cases crossed 10% initially. Reversing the order for all six
left only the single-pair case above 10% (+15.3%). Its eight fresh alternating
pairs had a median change of +5.9%. None crossed 10%, so it missed the
seven-of-eight investigation threshold. These six cases leave other workloads
unmeasured. Use the full workflow for broader coverage.

## Reproduce the sample

From the repository root with [benchmark prerequisites](README.md) installed,
use disposable checkouts because preparation rewrites the older benchmark
manifest and pins. The reporter repeats only cases that cross the threshold.

```sh
root=$(mktemp -d)
mkdir "$root/base" "$root/head"
git archive 0.10.0 | tar -x -C "$root/base"
git archive 0.11.0 | tar -x -C "$root/head"
python3 -B .github/benchmarks/prepare_base.py "$root/base/Benchmarks" "$root/head/Benchmarks" 0.10.0
python3 -B .github/benchmarks/report.py --base "$root/base" --head "$root/head" \
  --output "$root/results" \
  --case Centrality/PageRank/sparse-5k-d8 --case Distance/BFS/corridor-4000 \
  --case ShortestPath/BellmanFord/sparse-500-d8 --case ShortestPath/Dijkstra/single-pair-10k \
  --case ShortestPath/Dijkstra/sparse-1k-d8 --case Snapshots/DFS/previous-1000
echo "$root/results"
```
