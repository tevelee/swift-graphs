# Shared graph checks

[Unified graph verification](../../Verification/Overview.md) shows how the runners use the same path example. This directory owns the parts of a check that can be expressed in terms of the original input and a returned result.

| Source | Responsibility |
|---|---|
| [GraphSpec.swift](Sources/GraphChecks/GraphSpec.swift) | Store a vertex count and ordered arcs with separate weights and capacities. A position in the arc array identifies one edge. |
| [Reference.swift](Sources/GraphChecks/Reference.swift) | Calculate hop counts, components, bridges, cuts, forests, cliques and loopless routes independently of Graphs. |
| [ShortestPaths.swift](Sources/GraphChecks/ShortestPaths.swift) | Compute bounded walk costs and detect reachable negative cycles. Check a returned `Route` against the original arcs and report a `PathIssue` with a stable rule and evidence. |
| [PathExample.swift](Sources/GraphChecks/PathExample.swift) | Keep small, nonnegative shortest-path queries that Swift Testing, the isolated verifier and the algorithm fuzzer all exercise. |

The [root manifest](../../Package@swift-6.2.swift) compiles these sources for the property tests. The [local package](Package.swift) exposes them to the two standalone tools. Keep this module independent of Graphs, Testing, the worker protocol and libFuzzer.

## Adding a check

1. Express the input in original vertex IDs and edge positions. Include isolated vertices. Preserve edge order, parallel edges, direction and loops. Keep worker settings, byte decoding and generator bounds in the runner.
2. Compute the expected answer from those inputs independently of Graphs. Keep exponential checks on small graphs. The caller must bound arithmetic or choose a wider numeric type.
3. Translate the library result back to input IDs, including unknown IDs so the checker can reject them. Validate the witness as well as the optimum. See [ShortestPaths.swift](Sources/GraphChecks/ShortestPaths.swift).
4. Exercise both valid and deliberately incorrect answers in [GraphChecksTests](../GraphsPropertyTests/GraphChecksTests.swift). Add an applicable reduced query once to [PathExample.regressions](Sources/GraphChecks/PathExample.swift). Keep runner-specific evidence such as raw parser bytes and worker crash records in its original format.

Run `GRAPHS_PROPERTY_TESTS=1 swift test --filter GraphChecksTests` at the repository root. The [properties](../../PropertyTesting/README.md) continue to shrink in Swift Testing. Independent comparisons with other libraries should stay external to these checks.
