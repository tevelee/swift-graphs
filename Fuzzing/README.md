# Coverage-guided graph checks

See [Unified graph verification](../Verification/Overview.md) to choose a runner. Use fuzzing to explore code paths that structured graph generators rarely exercise. [libFuzzer](https://llvm.org/docs/LibFuzzer.html) mutates input bytes and retains those that reach new code. AddressSanitizer checks the instrumented code for memory errors. Explicit result checks can also expose wrong answers without a memory error.

## Run locally

Use the official Swift 6.3 Linux image or a [swift.org toolchain](https://www.swift.org/install/) with libFuzzer. On macOS, set `SWIFT` to the path of that toolchain's `swift` executable if the default compiler comes from Xcode. From the repository root, run either target.

```sh
Verification/run --runner fuzz FuzzAlgorithms 5 -seed=72601
Verification/run --runner fuzz FuzzReaders 60
```

The [common launcher](../Verification/run) passes these arguments to [Fuzzing/run](run). The [standalone package](Package.swift) builds Graphs with the Full trait. Run `swift test --package-path Fuzzing` for the [decoder tests](Tests/FuzzInputsTests/GraphInputTests.swift) with an ordinary Swift toolchain. The [driver](Sources/FuzzInputs/Driver.swift) also accepts one file in an uninstrumented build for a quick replay. Use the launcher for sanitizer checks.

The duration is in seconds and defaults to 60. Extra arguments go to libFuzzer. Each target reads the checked-in seeds and grows its own local corpus in `Fuzzing/.fuzz/<target>/corpus`. A seed alone cannot reproduce a changing corpus. Save the input bytes.

## Replay a failure

The driver exits with a failure when a check fails, a sanitizer reports an error, or one input exceeds ten seconds. Look for the artifact path and Base64 input at the end of the log. Replay one file from the repository root.

```sh
Verification/run --runner fuzz FuzzReaders --replay Fuzzing/Corpus/Readers/combining-mark
Verification/run --runner fuzz FuzzAlgorithms --replay Fuzzing/Corpus/Algorithms/reopen
```

For a new failure, pass the saved file in `Fuzzing/.fuzz/<target>/artifacts/` or the downloaded CI artifact. After building, libFuzzer can reduce a crashing input.

```sh
Fuzzing/.build/release/FuzzReaders -minimize_crash=1 -max_total_time=60 \
  -exact_artifact_path=reduced "$FAILING_INPUT"
Verification/run --runner fuzz FuzzReaders --replay reduced
```

Verify that the reduced input triggers the same check. Keep its smallest useful graph in a library regression test. Add a seed here when it opens up a new class of inputs.

## How the targets use the verification layer

| Target | Input | Correctness checks | What to keep |
|---|---|---|---|
| [FuzzAlgorithms](Sources/FuzzAlgorithms/FuzzAlgorithms.swift) | [GraphInput](Sources/FuzzInputs/GraphInput.swift) decodes bytes into a query and a shared `GraphSpec`. | [GraphChecks](../Tests/GraphChecks/README.md) validates results against the original arcs. Some operations also compare strategies. | Keep the exact bytes for replay. Add a small nonnegative path query to [PathExample.regressions](../Tests/GraphChecks/Sources/GraphChecks/PathExample.swift) when it applies across runners. |
| [FuzzReaders](Sources/FuzzReaders/FuzzReaders.swift) | The first byte chooses a mode. The rest can include syntax errors or Unicode boundaries that a graph model cannot preserve. | Check the first parse against known structure when available, then check incidences and stable serialization. | Keep the mode byte and payload together. Store useful inputs in [Corpus/Readers](Corpus/Readers). |

Only the algorithm target runs the shared path examples before a campaign. Both targets use libFuzzer to explore their own checked-in and local byte corpora. A single-file replay bypasses the fixed examples and mutation. A failure during the fixed checks can be investigated with `swift test --enable-all-traits --filter sharedShortestPathRegressions` for the strategies that Swift Testing covers.

## What the inputs mean

### FuzzReaders

The first byte modulo four selects JSON, GraphML, DOT or a generated DOT identifier. JSON and DOT try to parse the remaining bytes. Rejection is allowed. Accepted graphs must survive writing and reading with identical outgoing incidences, including multiplicity, and identical output on the next write.

GraphML generates a graph of one to eight vertices and up to 48 edges. The first payload byte chooses the order of the graph. The high and low nibbles of each following byte choose the endpoints. The same bytes supply Unicode identifiers restricted to XML 1.0 scalars. The writer and reader must reproduce the generated adjacency lists, including isolated vertices and loops. Outside Linux this mode also tries the bytes directly as XML.

The [Linux smoke run](https://github.com/tevelee/swift-graphs/actions/runs/48968016160) stopped in Swift 6.3 FoundationXML parsing malformed attributes. On Linux the target exercises well-formed GraphML only, with the sanitizer defaults. This leaves raw malformed XML handling on Linux outside the campaign.

The fourth mode turns the remaining bytes into a vertex name. It constructs two distinct vertices, a self-loop and two parallel edges, then checks every restored endpoint against the original graph. This catches a bad first parse even when reserialization of the damaged graph is stable. The seed `03 CC 81` places a combining accent immediately after a quote.

### FuzzAlgorithms

The [parallel-edge example](../Verification/Overview.md#a-shortest-path-with-parallel-edges) illustrates why the harness maps returned edge descriptors back to input positions. The shared validator can catch a path that visits the right vertices but takes the expensive parallel edge.

Byte zero selects 1–14 vertices. The second byte modulo the vertex count gives the source, and its upper nibble modulo that count gives the goal. Up to 48 triples select a source, destination and index into the magnitude table. Loops, isolated vertices, zero weights and parallel edges are valid.

- An independent calculation on the raw arcs minimizes integer costs over walks of at most V − 1 edges. It checks distances from the selected source and validates path existence, endpoints, continuity and total cost for eight strategies. A* alternates exact and zero estimates to exercise reopening.
- Path weights are capped at 2⁴⁰ to keep the tested integer sums exact in Double. Flow capacities can be as large as `Int.max >> 6`. The minimum-cost flow probe uses smaller bounds so the accumulated cost fits in Int.
- The three maximum flow strategies must agree on flow value. Up to seven vertices, independent enumeration also checks the optimum flow and global cut weight. All three spanning forest weights must match the independent reference. Deleting each input edge in turn determines the expected bridges. Breadth-first search over the original arcs supplies the expected hop counts. VF2 must find a self-isomorphism. Every oriented incidence is checked against the bridge list and the sides of the global minimum cut. Additional algorithms run to catch traps, timeouts and sanitizer errors.

## Continuous discovery

[Graph fuzzing](../.github/workflows/fuzzing.yml) runs the decoder tests and both targets on pull requests that change the fuzz package, shared checks, launcher or workflow. Each target gets 15 seconds on those pull requests and five minutes on the nightly schedule. Manual runs accept a duration and optional seed. Successful scheduled runs cache both working corpora for later runs. The job summary lists input counts and new corpus entries. The `graph-fuzzing` artifact contains logs and any failing inputs for 30 days.
