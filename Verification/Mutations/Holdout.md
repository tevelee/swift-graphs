# Do the new tests catch other faults?

The [first comparison](Sampling.md) led to 20 public client tests. We kept those tests fixed
and ran them against every other eligible Muter switch in the same 25 files. Two files had
only one switch. That left [230 other changes in 23 files](holdout.tsv).

This measures how the tests generalize within files we already knew had gaps. The files
were selected because one change had escaped both original layers. Larger files contribute
more switches here. The results cannot be extrapolated to the library as a whole.

## What the tests caught

The 20 tests detected **84 of 230** changes by assertion. Eight runs crashed, three timed
out and 135 passed. To measure how many detections the new tests added, we ran the original
2,012 ordinary tests against all 84. Each ordinary survivor then ran the original 130
properties. A crash or timeout in either layer leaves the comparison inconclusive.

| Original suite on the 84 detections | Changes |
| --- | ---: |
| Also detected by an ordinary assertion | 40 |
| Ordinary run crashed | 24 |
| Ordinary run timed out | 6 |
| Passed ordinary tests, checked with properties | 14 |

Of the 30 interrupted ordinary runs, 29 had already recorded an issue. We count a
completed assertion failure only when Swift Testing exits with status 1.

The properties caught two of the 14 changes, in isomorphism search and contraction
hierarchy preprocessing. **Twelve changes passed both original layers and failed the
new tests.** Six affected minimum cut equality, two articulation point equality, two
Louvain community detection, one link strength validation and one isomorphism search.
Several switches can affect the same contract.

## A second change in each file

We also checked the next switch in the original SHA-256 order in every file, regardless
of the new tests' outcome. Eight of these 23 changes were already among the 84 detections,
so the original suite ran on 99 distinct switches. This separates the search for missed
faults from the comparison conditioned on a new assertion failure.

The ordinary suite detected 12 of these 23 changes, crashed on two and timed out
on one. The depth-first search change that timed out also exceeded the client
timeout. The original property tests ran on the remaining eight changes.

The property for equality and hashing caught the topological sort change. Among the
seven remaining changes, the 20 client tests caught three. The other four skipped
candidate edge observations in Welsh–Powell, suppressed the starting vertex in either
Hamiltonian path strategy or skipped a call in an unused random generation helper.
The follow-up tests catch the three event changes. [PR #131](https://github.com/tevelee/swift-graphs/pull/131)
removes the unused helper.

[Property witnesses](holdout-seeds.tsv) records an isolated reproduction for each of the
three detections across both comparisons. The isomorphism check exhaustively enumerates
small graphs. Its dash means no seed is needed. The other two rows retain the original
failing seeds. Each property passed on its own with the mutation and seed unset.

## Follow-up tests

After inspecting the results we added four more tests. We replayed them separately
against the 25 switches in their five files, using the same instrumented library.
The [17 assertion failures](follow-up.tsv) include changes covered elsewhere.
They do not count toward the 84 detections above.

| Public client test | Revision | Assertion failures |
| --- | --- | ---: |
| Compare the sorted vertices, cycle flag and cycle witness independently | 6a514384 | 5 |
| Match both Hamiltonian path strategies' vertex observations to a path around a ring | b7f96594 | 2 |
| Observe the edges of leaves competing for the first color in Welsh–Powell | 22563de5 | 6 |
| Observe vertex creation and check which random generator is used for construction and appending | 27113278 | 4 |

## What escaped the four follow-up tests?

We [rechecked the eight survivors](survivors.tsv) against the original suite and
the same client files with one more test in `HamiltonianStartTests.swift` at
`b1ba7987`. The original 2,012 ordinary tests ran on all eight switches. The 130
properties ran on the five ordinary survivors.

| Change | Original suite | Five follow-up tests |
| --- | --- | --- |
| Drop a Welsh–Powell skip or assignment event (2) | Detected both | Passed both |
| Prefer the higher out-degree successor | Detected | Detected |
| Prefer the higher out-degree start | Passed | Detected |
| Skip calls in unused generation helpers (2) | Passed both | Passed both |
| Omit the cycle flag or cycle vertices from the hash (2) | Passed both | Passed both |

**One additional detection.** Every vertex on the original ring has the same
out-degree. In the new example, 0 and 1 each have two outgoing edges and 2 has
only one, to 1. Every start admits a Hamiltonian path. Reversing the start
comparison returns `[0, 2, 1]` instead of `[2, 1, 0]`. Both paths are valid, so
checking the path alone for validity misses the change.

[PR #131](https://github.com/tevelee/swift-graphs/pull/131) removes the two unused
helpers. The hash changes can increase collisions, which Swift permits for unequal
values. These rechecks reuse known switches and stay separate from the holdout totals.

## Replay

Follow [the baseline setup](Sampling.md#reproduce-the-baseline) through the instrumented
build on Apple silicon. Leave the exported test sources unchanged. The replay links the
pinned public client files against that build's objects. It reads them from local Git
history. In a clone without the PR commits, fetch the relevant heads first.

```sh
for pr in 102 103 104 105 106 107 130 131; do
    git fetch origin "refs/pull/$pr/head:refs/remotes/origin/pr/$pr"
done

"$tools/replay-sample" --holdout "$work/base_mutated" "$work/holdout-logs" > "$work/holdout.tsv"
"$tools/replay-sample" --follow-up "$work/base_mutated" "$work/follow-up-logs" > "$work/follow-up.tsv"
"$tools/replay-sample" --survivors "$work/base_mutated" "$work/survivor-logs" > "$work/survivors.tsv"
python3 -B "$tools/test-sample"
```

Append one or more exact switch names after the fresh log directory for a shorter replay.
The script verifies the inventory and the test counts on an unmodified control before
enabling individual switches. It gives each client run 60 seconds and each original
layer 120 seconds. The recorded run used up to three client, four ordinary and two
property workers. The replay runs serially. Timeouts and unseeded property inputs can vary.

In `holdout.tsv`, `rank` starts at 2 because rank 1 belongs to the original sample.
`new_tests` and `new_evidence` describe the 20 client tests. `ordinary` and `properties`
show the original layers, with `evidence` for the last one run. A dash in an outcome
column means the layer did not run. Evidence is a failing test, a signal number, a count
of passing tests or a dash for a timeout or skipped comparison.

In `survivors.tsv`, the same columns describe the five follow-up tests and the
original layers. This mode selects only switches marked `survived` in the pinned
`follow-up.tsv` and runs the original suite regardless of the new test result.

To reproduce one property failure, use a row from `holdout-seeds.tsv` after the build.
Run inside the instrumented package with the switch set to 1 and the property name as
the test filter. For example, the following should report inconsistent hashes for equal
results. Omit `PROPERTY_SEED` for the exhaustive check.

```sh
(
    cd "$work/base_mutated"
    GRAPHS_PROPERTY_TESTS=1 SWIFT_DETERMINISTIC_HASHING=1 \
    TopologicalSort_ChangeLogicalConnector_100_82_4058=1 \
    PROPERTY_SEED='dhPkppb6rlgnUuvg+SGKgu7R/pwZ1NEwUU5BVjwcseQ=' \
        swift test --skip-build --enable-all-traits --filter equalResultsObeyHashableLaws
)
```
