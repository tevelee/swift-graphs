# Shared graph checks

Keep the definition of a correct answer here. Swift Testing, the isolated worker verifier and the instrumented algorithm fuzzer supply inputs and report failures in their own formats. The code here depends only on the Swift standard library. The Swift 6.2 root manifest builds it directly for tests. Standalone tools use the local manifest in this directory. The Graphs product has no dependency on either target.

## Adding a check

1. Express the input in original vertex IDs and edge positions. Include isolated vertices. Preserve edge order, parallel edges, direction and loops. Keep worker settings, byte decoding and generator bounds in the runner.
2. Compute the expected answer from those inputs independently of Graphs. Keep exponential checks on small graphs. The caller must bound arithmetic or choose a wider numeric type.
3. Translate the library result back to input IDs, including unknown IDs so the checker can reject them. Validate the witness as well as the optimum. See [ShortestPaths.swift](Sources/GraphChecks/ShortestPaths.swift).
4. Exercise both valid and deliberately incorrect answers in [GraphChecksTests](../GraphsPropertyTests/GraphChecksTests.swift). Add an applicable reduced query once to [PathExample.regressions](Sources/GraphChecks/PathExample.swift). Keep runner-specific evidence such as raw parser bytes and worker crash records in its original format.

Run `swift test --filter GraphChecksTests` at the repository root. The [properties](../../PropertyTesting/README.md) continue to shrink in Swift Testing. Independent comparisons with other libraries should stay external to these checks.
