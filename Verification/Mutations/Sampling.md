# Which changes escape the current tests?

At [072227ba](https://github.com/tevelee/swift-graphs/commit/072227ba14357cd8cbd8bb2bc07c81afe6333cc3),
we selected one deliberate implementation change per source file with an eligible Muter switch.
The [260 cases](sample.tsv) measure sensitivity to those specific changes.
Small files have the same weight as large files. The sample gives no estimate of the probability
that an arbitrary graph result is correct.

| Layer | Tried | Assertion failures | Crashes | Timeouts | Passed |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary tests | 260 | 179 | 42 | 13 | 26 |
| Properties on ordinary survivors | 26 | 1 | 0 | 0 | 25 |
| New tests on remaining survivors | 25 | 17 | 1 | 0 | 7 |
| Final outcome per change | 260 | 197 | 43 | 13 | 7 |

The existing tests detected **180/260 (69.2%)** by assertion. After adding tests for the
observed gaps, that rose to **197/260 (75.8%)** on the same sample. This measures closure of
known gaps. A [second comparison](Holdout.md) checks the same tests against 230 other
changes in the affected files. Of the original 42 crashes
and 13 timeouts, 28 and 12 respectively had already recorded an issue when execution stopped.
The timeout budget can be sensitive to machine load.

## How to read the cases

Each row names the source relative to `Sources/Graphs` and the Muter switch.
Its suffix identifies the operator, line, column and byte offset. A dash means a later layer
did not run or a field does not apply. Evidence names one failing test or the terminating signal.
Swift Testing runs concurrently, so a different failing test can appear first on replay.

* A detection requires exit 1 and a recorded Swift Testing issue.
* A crash requires a signal after the test run started. A timeout means 120 seconds elapsed.
  Both take precedence over any partial test results. Neither counts as an assertion detection.
* A survivor completed the layer with all tests passing. An unexpected exit or missing control
  invalidates the run. The ordinary and property controls passed 2,012 and 130 tests respectively.

The ordinary layer includes GraphsTests and GraphsPublicInterfaceTests. GraphsPropertyTests
ran only for ordinary survivors, with 100 inputs per randomized property and the default
exhaustive bounds. Its extra detection came from the deterministic
`familiesMatchTheirDefinitions()` check on wheel graphs. The generated inputs were not seeded.
The isolated verifier, Atlas and fuzz targets were outside this sample.
The [earlier campaign](../../PropertyTesting/README.md#earlier-full-campaign) had a different
revision, selection and budget. Comparing the two percentages would be misleading.

## What escaped both layers

Risk describes the effect of the injected change. High means a wrong answer, a broken edit or
a trap on a supported query. Medium covers observation, equality, ordering or validation contracts.
Low means no change to a public result was demonstrated. These cases are deliberate faults.

| Family | Risk | What the new tests exposed | Cases |
| --- | --- | --- | ---: |
| Labelled isomorphism | High | A loop at the wrong mapped endpoint can pass. Compare both vertex permutations. | 1 |
| Contraction hierarchies | High | A restored shortcut unpacks a more expensive route even when the distance is correct. | 1 |
| Traversal | High | Iterative deepening loses the depth used by a traversal policy. | 1 |
| Graph views | High | An edit disappears, a filtered child is misplaced or selecting complete pairs fails to restore symmetry. | 3 |
| Vertex ordering | High | An out-of-range position traps instead of returning nil. This was the additional crash. | 1 |
| Ordering and observation | Medium | Louvain ignores pass order. Welsh–Powell, Hamiltonian search, Ore and backtracking Dijkstra report missing or incorrect events. | 7 |
| Result equality | Medium | Minimum cuts or articulation results compare incorrectly when members change. | 2 |
| Input validation | Medium | Negative link strengths or out-of-range grid columns pass without the documented check. | 2 |

Seven low-risk changes still pass.

* **Four hashes** omit a field in topological sort, community detection, connected components
  and strongly connected components. Hash collisions are permitted. An assertion that unequal
  results must hash differently would be invalid.
* **Two internal comparisons** change equality for Prim queue entries and contraction hierarchy
  witness entries. The sampled queries still returned the expected answers. No equivalence
  claim is made for all inputs.
* **One internal random graph helper** skips forwarding. There were no call sites of
  `appendRandom` in the baseline package. Public generation uses `appendRandomGraph` directly.

## Reproduce the baseline

The recorded run used macOS arm64, Apple Swift 6.3.3, swift-collections 1.7.8,
swift-property-based 2.1.0, Python 3 and [Muter 17](https://github.com/muter-mutation-testing/muter/releases/tag/17).
The universal archive had SHA-256 `77d8fd147fadb25d838e8673cfc78747bf6f17c1b73727197b77c20e3ab54210`.
Run from the repository root with `muter` on PATH. The exported package and logs stay in a
temporary directory. The working tree stays untouched.

```sh
tools="$PWD/Verification/Mutations"
work=$(mktemp -d)
mkdir "$work/base"
git archive 072227ba | tar -xf - -C "$work/base"
cat > "$work/base/muter.conf.yml" <<YAML
executable: $(xcrun -f swift)
arguments:
- test
- --enable-all-traits
exclude:
- /Benchmarks/
- /Examples/
- /Snippets/
- /Fuzzing/
- /Macros/
- /PropertyTesting/
- /Verification/
- /Mutation/
- Package@swift
YAML
(cd "$work/base" && muter mutate-without-running --skip-update-check)
"$tools/prepare-sample" "$work/base"
(cd "$work/base_mutated" && GRAPHS_PROPERTY_TESTS=1 swift build --build-tests --enable-all-traits)
"$tools/replay-sample" "$work/base_mutated" "$work/logs" > "$work/results.tsv"
```

Muter emitted 2,378 switches in 262 files. Three switches in DisabledTraits were inactive
with all traits enabled. A fourth removed a required return in `observingCycleEdges`.
The preparation script restores those branches and makes each file's switch visible to
`@inlinable` code. Of 2,374 candidates it picks the smallest SHA-256 digest of the UTF-8
string `072227ba/<switch>` in each file. It checks all 260 choices before writing.

For a shorter replay pass one or more exact switch names after a fresh log directory.
The script uses Xcode's SwiftPM test helper, sets `SWIFT_DETERMINISTIC_HASHING=1`,
checks both controls, and starts a fresh process for each switch and layer. It runs serially.
The recorded run used up to four ordinary workers and two property workers.
Run `python3 -B Verification/Mutations/test-sample` to check the outcome rules and switch repair.

## Replay the added tests

The `new_tests` column uses only the 20 new public client tests. The control passed all 20.
They were linked against the same instrumented library objects and run one switch at a
time with a 60-second timeout. The deterministic examples live in these public client files.

| Revision | File in Tests/GraphsPublicInterfaceTests |
| --- | --- |
| 1d0060dc | LabelledIsomorphismTests.swift |
| c541653d | ImprovedRouteTests.swift |
| 81116229 | PropertyViewEditTests.swift |
| d13a838a | GraphResultContractTests.swift |
| 744eac3e | StrategyEventContractTests.swift |
| 1d5f9bd5 | GraphPositionTests.swift |

After running the baseline, copy the files from the listed commits into the exported
instrumented package. For example, to check the shortcut regression with SwiftPM, run
the following from the repository root with the same `work` variable.

```sh
file=Tests/GraphsPublicInterfaceTests/GraphResultContractTests.swift
git show "d13a838a:$file" > "$work/base_mutated/$file"
(
    cd "$work/base_mutated"
    export GRAPHS_PROPERTY_TESTS=1 SWIFT_DETERMINISTIC_HASHING=1
    testName=restoredHierarchyUnpacksTheCheaperOfTwoShortcuts
    swift test --enable-all-traits --filter "$testName" &&
    env ContractionHierarchyCodable_RelationalOperatorReplacement_97_56_4647=1 \
        swift test --enable-all-traits --skip-build --filter "$testName"
)
```

The first invocation should pass. The second should report an incorrect vertex sequence.
Check the failing assertion before attributing a nonzero exit to the change.

## Do different tests catch the same known faults?

A separate experiment used the [seven fixed faults in PR 103](https://github.com/tevelee/swift-graphs/pull/103).
These are independent of the 260 Muter switches. The ordinary controls passed all eight named
tests and their assertions detected all seven faults, one process at a time.

With the earlier stabilization changes applied locally, 139 property tests detected five
of the seven faults. The two missing cases were a parallel edge in an incoming row and a
zero-cost continuation at the exact cost limit. The bounded enumerations in
`BoundaryProperties.swift` (145e091b) found minimal examples for both.

| Fault | Property witness |
| --- | --- |
| Drop a parallel incidence | Two loops on one vertex have distinct original edge IDs. The index must return both. |
| Publish tentative distance | Expansion budgets admit only settled labels. |
| Skip a zero-cost continuation | At limit zero the edge 0 → 1 of cost zero must still reach 1. |
| Keep a stale predecessor | A settled route must have the certified cost after an improvement. |
| Drop an isolate | A structural round trip must preserve the vertex count. |
| Restart a saved search | The cache check rejects settling the same vertex twice. |
| Return a smaller matching | The matching must agree with the size of its covering certificate. |

The combined 141-property control passed and the suite then detected all seven faults.
[Property witnesses](property-witnesses.tsv) records one independently replayed property per
fault, including the five original failing seeds. A dash denotes deterministic enumeration.
A fresh random sample can vary.

This comparison used a local integration of PRs 87–105, plus the cycle event tests at
b923ccb0 and the two boundary properties. In particular the budget, cache and certificate
properties came from eaec51d9, 45e3a3a4 and a00a217a. It describes the combined test suite.
The fixed CI check runs the eight named ordinary tests.

With those changes and PR 103 present, create the instrumented package from the repository root.

```sh
probe=$(mktemp -d)
python3 - "$probe" <<'PYTHON'
import json, runpy, sys
from pathlib import Path
tools = runpy.run_path("Verification/Mutations/run")
tools["instrument"](Path(sys.argv[1]), json.loads((tools["HERE"] / "faults.json").read_text()))
PYTHON
(cd "$probe" && GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits --filter BoundaryProperties)
```

To replay a property inside that copy, set
`GRAPHS_TEST_FAULT` to the fault ID, `GRAPHS_PROPERTY_TESTS=1` and, for generated witnesses,
`PROPERTY_SEED` to the recorded seed. Run `swift test --enable-all-traits --filter <property>`.
Check that the failure names the expected assertion. A fixed seed that stops reproducing
can itself produce a testing issue. Unset both the fault and the seed for the passing control.
