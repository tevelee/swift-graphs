# Coverage-guided graph checks

[libFuzzer](https://llvm.org/docs/LibFuzzer.html) mutates inputs and retains those that reach new code. This SwiftPM package builds the library with the Full trait and AddressSanitizer. The root package has no dependency on the fuzz targets.

Use the official Swift 6.3 Linux image or a [swift.org toolchain](https://www.swift.org/install/) with the libFuzzer runtime. On macOS, set `SWIFT` to the swift.org compiler path if the default compiler is from Xcode.

```sh
Fuzzing/run FuzzReaders 60
Fuzzing/run FuzzAlgorithms 60 -seed=72601
```

The duration is in seconds and defaults to 60. Extra arguments go to libFuzzer. Each target reads the checked-in seeds and grows its own local corpus in `Fuzzing/.fuzz/<target>/corpus`. A seed alone cannot reproduce a changing corpus. Save the input bytes.

## Replay a failure

The driver exits with a failure when a check fails, a sanitizer reports an error, or one input exceeds ten seconds. Look for the artifact path and Base64 input at the end of the log. Replay one file from the repository root.

```sh
Fuzzing/run FuzzReaders --replay Fuzzing/Corpus/Readers/combining-mark
Fuzzing/run FuzzAlgorithms --replay Fuzzing/Corpus/Algorithms/reopen
```

For a new failure, pass the saved file in `Fuzzing/.fuzz/<target>/artifacts/` or the downloaded CI artifact. After building, libFuzzer can reduce a crashing input.

```sh
Fuzzing/.build/release/FuzzReaders -minimize_crash=1 -max_total_time=60 \
  -exact_artifact_path=reduced "$FAILING_INPUT"
Fuzzing/run FuzzReaders --replay reduced
```

Verify that the reduced input triggers the same check. Keep its smallest useful graph in a library regression test. Add a seed here when it opens up a new class of inputs.

## What the inputs mean

### FuzzReaders

The first byte modulo four selects JSON, GraphML, DOT or a generated DOT identifier. The first three modes try to parse the remaining bytes. Rejection is allowed. Accepted graphs must survive writing and reading with stable vertex and edge counts and identical output on the next write.

The fourth mode turns the remaining bytes into a vertex name. It constructs two distinct vertices, a self-loop and two parallel edges, then checks every restored endpoint against the original graph. This catches a bad first parse even when reserialization of the damaged graph is stable. The seed `03 CC 81` places a combining accent immediately after a quote.

### FuzzAlgorithms

Byte zero selects 1–14 vertices. The second byte modulo the vertex count gives the source, and its upper nibble modulo that count gives the goal. Up to 48 triples select a source, destination and index into the magnitude table. Loops, isolated vertices, zero weights and parallel edges are valid.

- An independent calculation on the raw arcs minimizes integer costs over walks of at most V − 1 edges. It checks distances from the selected source and validates path existence, endpoints, continuity and total cost for eight strategies. A* alternates exact and zero estimates to exercise reopening.
- Path weights are capped at 2⁴⁰ to keep the tested integer sums exact in Double. Flow capacities can be as large as `Int.max >> 6`. The minimum-cost flow probe uses smaller bounds so the accumulated cost fits in Int.
- The three maximum flow strategies must agree on flow value. The three spanning forest strategies must agree on weight. VF2 must find a self-isomorphism. Additional algorithms run to catch traps, timeouts and sanitizer errors.

## Continuous discovery

On Linux, malformed XML can leak a diagnostic string in [Swift 6.3 FoundationXML](https://github.com/swiftlang/swift-corelibs-foundation/blob/swift-6.3.3-RELEASE/Sources/_CFXMLInterface/CFXMLInterface.c#L320-L322). The reader runner suppresses only that function in LeakSanitizer. Set `LSAN_OPTIONS=print_suppressions=1` to run with no project suppressions. The algorithm target uses the sanitizer defaults.

[Graph fuzzing](../.github/workflows/fuzzing.yml) runs both targets for 15 seconds on changes to this package or workflow, and five minutes each on the nightly schedule. Manual runs accept a duration and optional seed. Successful scheduled runs cache both working corpora for later runs. The job summary lists input counts and new corpus entries. The `graph-fuzzing` artifact contains logs and any failing inputs for 30 days.
