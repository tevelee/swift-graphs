# Contributing to swift-graphs

Thank you for your interest in contributing! swift-graphs is a protocol-oriented graph algorithms library for Swift, inspired by the [Boost Graph Library](https://www.boost.org/doc/libs/1_89_0/libs/graph/doc/table_of_contents.html). Contributions of all kinds are welcome — new algorithms, bug fixes, documentation improvements, and performance work.

---

## Getting started

**Prerequisites:**
- Xcode 16+ or a Swift 6.2+ toolchain (download from [swift.org](https://swift.org/download/))
- `git clone https://github.com/tevelee/swift-graphs.git && cd swift-graphs`

**Build:**
```bash
swift build
```

**Run the full test suite** (required before submitting a PR):
```bash
# Default traits only (Pathfinding + Connectivity + Planarity + DerivedGraphs) — what most users get
swift test -Xswiftc -warnings-as-errors

# All traits and property tests (Swift 6.2+)
GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits -Xswiftc -warnings-as-errors
```

On Swift 6.2 and newer, `GRAPHS_PROPERTY_TESTS=1` adds `GraphChecks`, `GraphsPropertyTests` and their test dependency `swift-property-based` for that command. Ordinary builds and tests omit them, even with all traits enabled. CI opts in for the test and coverage jobs. To run just the [property tests](PropertyTesting/README.md), use `Verification/run --runner properties --profile quick`.

CI treats Swift compiler warnings as errors and requires all [code style checks](#code-style) to pass.

GitHub runs at most five macOS jobs at a time for the whole account. PRs use them only to test Swift 6.0 and Swift 6.4 with all traits, and to build for Apple’s other platforms when a package manifest changes. All of these use Apple Silicon. Tests for every supported Swift version run on Linux. Pushes to `main` test Swift 6.0 through 6.4 on macOS, run CodeQL’s Swift analysis and compare the declarations that need Apple’s `simd` module. To run every macOS test on a branch before merging, start the CI workflow manually. Keep new PR jobs on Linux unless they need an Apple platform.

> **Why two commands?** swift-graphs uses Swift Package Manager traits (in `Package@swift-6.2.swift`) to let users opt out of algorithm families they don't need. The default build compiles only the most common ones; `--enable-all-traits` compiles every algorithm family. CI checks both.

### Graph diagram snapshots

On macOS with Swift 6.2 or newer, opt in to [Point-Free SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing) to compare the [diagram gallery](Examples/GraphDiagrams.md). Ordinary builds and tests omit this dependency. The geometry tests run with the default test suite on macOS.

```bash
GRAPHS_SNAPSHOT_TESTS=1 swift test --filter DiagramSnapshots -Xswiftc -warnings-as-errors
```

The PNG references use SwiftUI `ImageRenderer` at 2× on macOS 27.0.1 with Xcode 26.6. System fonts and symbols can vary across macOS versions. To accept an intentional change, set `SNAPSHOT_TESTING_RECORD=all` for one run. Recording reports failures so you can inspect the new PNGs. Rerun without the variable to compare the images.

### Swift 6.2 debug builds

On macOS, the Swift 6.2 release toolchain from swift.org can abort while
emitting debug information for an observed strategy. Check for both
`Failed to reconstruct type` and the compiler's suggestion to pass
`-disable-round-trip-debug-types`. If both appear, retry locally with
the same traits and test selection, adding the flag through SwiftPM.

```bash
GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits -Xswiftc -warnings-as-errors \
  -Xswiftc -Xfrontend -Xswiftc -disable-round-trip-debug-types
```

This disables the compiler's debug type reconstruction assertion for that
build. Debug symbols, test assertions and warnings as errors stay enabled.
Keep the standard commands above for other toolchains and CI.

---

## Development workflow

1. **Fork** the repository and create a branch from `main`:
   ```bash
   git checkout -b feature/my-algorithm
   ```

2. **Write tests first** (TDD). New behaviour must have a failing test before any implementation. See the [Testing](#testing) section.

3. **Implement** the minimal code to make the test pass.

4. **Verify** locally:
   ```bash
   GRAPHS_PROPERTY_TESTS=1 swift test --enable-all-traits -Xswiftc -warnings-as-errors
   swift-format lint --strict --recursive Sources Tests
   swiftformat Sources Tests --lint
   swiftlint lint --strict
   ```

5. **Open a PR** against `main`. Fill in the PR template — especially the checklist. Add a [changelog entry](#changelog) if the change affects people who use the library.

---

## Adding a new algorithm

Keep the graph-facing operation and its strategy protocol in `Sources/Graphs/AlgorithmDefinitions/`. Add a strategy beside existing implementations of that operation in `Sources/Graphs/AlgorithmImplementations/`. See the [algorithm implementation guide](Sources/Graphs/Graphs.docc/Concepts/AddingAnAlgorithm.md).

A derived query can expose a direct graph operation when it reuses existing algorithms and has no independent strategy choice or event contract. For example, `components.condensation(using:)` accepts the strongly connected components strategy and reuses its result. Keep the public query in `AlgorithmDefinitions` and place internal search state and reusable helpers under `AlgorithmImplementations`. Introduce a new strategy protocol when callers need to vary the algorithm or observe its own events.

Name the parts by their role:

| Part | Name | Examples |
| --- | --- | --- |
| Query on a graph | The result it returns | `shortestPath(from:to:)`, `coloring()` |
| Strategy protocol | The task, then `Algorithm` | `ShortestPathAlgorithm`, `ColoringAlgorithm` |
| Factory | The algorithm or technique, without the task | `.dijkstra(weight:)`, `.bfs()` |
| Strategy | The factory’s name | `Dijkstra`, `PageRank`, `Kruskal` |
| Strategy whose factory’s name does not identify the algorithm | The factory’s name, then the task | `GreedyColoring`, `BreadthFirstSearch`, `DepthFirstTopologicalSort` |
| Variant of a strategy | What differs, then the strategy | `OrderedDepthFirstSearch`, `BidirectionalDijkstra` |
| Sequence that a search returns | The strategy, then `Visits`. Its element is `Visit`. | `DijkstraVisits`, `DijkstraVisits.Visit` |
| Events and their selectors | `Event` and `EventCases` inside the strategy | `Dijkstra.Event` |

For strategy-specific selectors, conform `Event` to `HasEventCases` and declare `public typealias Cases = EventCases` inside it. Strategies that reuse an event type inherit its selectors. See [Observing Algorithms](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md#give-a-custom-event-its-own-menu).

A factory’s name does not identify the algorithm if it is a technique that also solves other tasks, such as greedy choice, depth-first search or union–find, or if several algorithms share it, as Tarjan’s do. Take the task from the protocol’s name.

Spell out breadth-first, depth-first, minimum and maximum in type names. Give an option the same label in the factory and in the strategy, as in `.kruskal(weight:)` and `Kruskal(weight:)`. Use `.bfs()` and `.dfs()` as the sole factory names for breadth-first and depth-first strategies. Keep options such as `order:` and `maxLength:` on those factories.

`Verification/check-strategy-families` checks these names. If one strategy serves several factories and no single name fits, add it to the exceptions there with a reason.

Declare each static factory on the operation’s protocol and constrain `Self` to the concrete strategy. Repeat the declaration on each independent protocol that accepts it. For example, `.dijkstra(weight:)` belongs on both `SearchAlgorithm` and `ShortestPathAlgorithm`. Check what a refinement already inherits before adding a declaration. Keep factories off `AlgorithmObserving` because every observable operation inherits its completions. A modifier chain such as `.bfs().allPairs()` needs its own starting factory on the adapter’s protocol.

When two protocols offer the same factory, test a generic helper constrained to both. If Swift finds two equally good candidates, specialize one extension using a conformance the concrete strategy already has. For example, `extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm` gives Swift a more specific Dijkstra factory. Keep the condition on the extension so Swift can rank the declarations. Check the individual operations and their combinations with `Verification/check-public-api`.

Run `Verification/check-algorithm-completions` to compare [SourceKit suggestions](Verification/README.md#algorithm-completions) with the inline snapshots. The command checks Core, default and Full clients plus clients enabling only Tours, Cliques or Isomorphism. Check both the operations that should suggest the factory and those that should omit it. Pair a suggestion with a [compiling example](Verification/Tests/GraphCompilationTests/SearchFactoryTests.swift) for each supported spelling, including calls that omit the weight.

Compile the [generic clients](Tests/GraphsPublicInterfaceTests/WeightedFactoryTests.swift) with the trait enabled and disabled. Keep modifier chains usable with the same argument types in both builds so the diagnostic can identify the required trait.

For a trait-gated feature, choose a trait in [Package@swift-6.2.swift](Package@swift-6.2.swift) and use the same `#if !GRAPHS_USES_TRAITS || GRAPHS_<CATEGORY>` condition on its implementation, factories, convenience overloads, and tests. The first clause keeps the feature available on toolchains that use the earlier manifests. Verify the default and all-traits builds when changing guards.

---

## Testing

Use the [unified verification guide](Verification/Overview.md) to choose a runner, reproduce a finding or add a correctness check. For quick feedback on generated inputs, run `Verification/run --profile quick` from the repository root.

Tests live in `Tests/GraphsTests/`, organised by category (`Core/`, `Algorithms/`, `Serialization/`, etc.). The library uses **Swift Testing** (`@Test`, `#expect`).

In [GraphsPublicInterfaceTests](Tests/GraphsPublicInterfaceTests), exercise new or changed public APIs through plain `import Graphs`. Use the same call syntax as a library client to check API visibility and type inference.

After a Swift 6.4 debug build, run `Verification/check-strategy-families` from the repository root.
It compiles clients for the public graph and strategy protocols in the built module.
Each refinement of `Graph` must accept its vertex and edge descriptors in that order.
An observed strategy must still satisfy the same operation with the same primary associated types and event type.
See the [family review](Verification/AlgorithmFamilies.md) for the corresponding call sites and defaults.

`Verification/check-public-dependencies` checks `Graphs` and, when present in the
same build, `GraphsSwiftUI`. It fails if a public declaration in either library
names a type from Swift Collections. Return `UniqueElements`, an array
or a type of your own instead, so that a new major version of the dependency does
not require one here.

To check unavailable factories on Swift 6.4, build the core module first.
The client check compiles a BFS control and verifies each weighted search's
Pathfinding diagnostic separately.

```bash
GRAPHS_PROPERTY_TESTS=1 swift test --disable-default-traits -Xswiftc -warnings-as-errors
CHECK_CORE_TRAITS=1 Verification/check-public-api -I "$(Verification/modules-path)"
```

Mark public generic functions `@inlinable`, so that clients can specialize them for their own types.
For a thin forwarding overload, consider `@export(implementation)` on Swift 6.3 and newer with an `@inlinable` fallback.
The caller then supplies the implementation, so keep algorithm bodies and protocol witnesses in the library.
Internal helpers already marked `@inline(__always)` can also avoid an unused out-of-line copy this way.
Keep the inlining decision separate and test the hot path, including reversed views and cache hits.
Measure both the [client build and the resulting executable](Benchmarks/README.md#client-compilation) before changing this boundary.
After a build with all traits, `Verification/check-specialization` names new functions that hide their bodies.
[Unspecialized.txt](Verification/Unspecialized.txt) lists the exceptions. For text formats and `Codable` conformances, building and parsing text takes most of the time.
Keep `BipartiteGraph.allVertices()` out of line so that the library owns the concrete type of its opaque sequence.
With `@inlinable`, an incremental build reused callers compiled for the previous iterator layout and crashed when they read a vertex.

An `@inlinable` function can only use declarations that are public or `@usableFromInline`. Expose as few as you can.
If a step runs once per call or works on plain integers, move it into a function that is `@usableFromInline` but not `@inlinable`.
The loops that call the client's graph, costs and closures then specialize, while the rest compiles once in the library.
See `PlanarityCore.embedding(of:)` and `ShortestPathsWithAllPredecessors.retainInputs(in:cancellation:)`.

The [source compatibility check](Verification/Compatibility/README.md) compares the candidate with the latest published release. CI fails on unreviewed declaration changes and on external client failures. See the guide for running the check and documenting intentional migrations.

The [Public API changes workflow](.github/workflows/api-diff.yml) compares the PR's prospective merge with its exact base commit, with default traits and with all traits enabled. It reports declaration and conformance changes and flags potential source breaks from Swift's API digester. Links next to each declaration open the corresponding line in the PR diff. Additions and edits use the new side, removals the old side. When the source location falls outside the diff or the prospective merge changes the file's line numbers, the link opens the pinned source instead. Symbols without a source location still appear in the report.

The API surface summary counts distinct instance method and property names across `Graph` and its refinements. It reports a name as removed only when its last visible method or property disappears. For example, moving `graph.diameter(weight: .value)` to `graph.diameter(weight: .value)` adds the property `distanceMetrics` and removes the direct name `diameter`. The [completion tests](Verification/README.md) check which suggestions appear for specific callers.

The advisory report appears in the workflow summary. On same-repository PRs, the bot updates one comment and removes it when a comparison finds no changes.

CI verifies the checked-out merge commit and its second parent against the workflow SHA and PR head. The [first parent](.github/api-diff/merge-parent) determines which paths changed, which cached baseline to read and which commit to rebuild if the cache misses. This keeps all three decisions consistent when the event records an older base.

The default and full Swift 6.4 Linux test jobs extract symbol graphs and Swift API digester snapshots from their compiled modules. They cannot see the few declarations that require Apple’s `simd` module. On `main`, Actions caches each baseline by commit, toolchain, platform and traits. A missing or damaged baseline is rebuilt from the exact base SHA. Each PR job compares the snapshots locally and uploads only the changes. The reporting job requires both results. PRs that leave library sources and manifests untouched skip comparison and clear stale comments.

For changes to the reporter or its workflows, run `python3 -B -m unittest discover -s .github/api-diff` on macOS or Linux. This includes a real Swift package with a non-default trait. Bump the cache schema in [.github/api-diff/action.yml](.github/api-diff/action.yml) if the snapshot format changes.

To reproduce the comparison with Swift 6.3, pass two separate package checkouts in before/after order. The script builds the `Graphs` target in each checkout.

```bash
python3 .github/api-diff/api_diff.py /path/to/base-checkout .
```

**Rules:**
- Write the failing test *before* any implementation (TDD).
- Every new public function, algorithm, or graph type needs at least one test.
- Cover edge cases: empty graphs, single-vertex graphs, disconnected components.

**Running specific tests:**
```bash
swift test --filter DijkstraTests
swift test --filter findsShortestPathAndFinalCosts
```

---

## Code style

Install the tools with `brew bundle install --file .github/Brewfile`. CI pins their versions in the [lint tools action](.github/actions/lint-tools/action.yml). Run the [verification commands](#development-workflow) from the repository root. The lint job checks `Sources` and `Tests` without changing files.

- [SwiftLint](.swiftlint.yml) checks Swift idioms and complexity. [Test overrides](Tests/.swiftlint.yml) allow longer test suites.
- Nick Lockwood’s [SwiftFormat](.swiftformat) checks modifier order, duplicate imports, comment markers and punctuation. The explicit rule list keeps new upstream rules opt-in.
- Apple’s [swift-format](.swift-format) handles layout, including four-space indentation and wrapping at 160 characters. It also requires empty array and dictionary literals, as in `var expanded: [Int] = []` and `var counts: [Int: Int] = [:]`.

Put access modifiers on individual declarations in extensions and prefer early exits with `guard`.

Apply automatic fixes in the same order as the PR workflow, then review the diff and rerun the checks.
```bash
swiftlint lint --fix
swiftformat Sources Tests
swift-format format --in-place --recursive Sources Tests
```

To run these tools before committing, enable the optional hook with `git config core.hooksPath .githooks`. It skips automatic fixes when you have unstaged edits in `Sources` or `Tests`.

---

## Documentation

Every public declaration must have a `///` doc comment. Doc comments should describe *what* the type/function does and any important complexity or constraints. After a debug build with all traits, `Verification/check-documentation` names new declarations without one. A member that satisfies a documented protocol requirement inherits its comment. [Undocumented.txt](Verification/Undocumented.txt) lists the declarations that predate the check.

Update the relevant [DocC article](Sources/Graphs/Graphs.docc) when adding an algorithm or changing how callers use a public API. Run `Verification/check-snippets` with Python 3 and Swift 6.2 or newer to exercise all snippets with the default traits and with Full. The checker runs up to four executables at a time, so keep each example independent. Add any narrower trait combinations advertised in the README or DocC to that script. The runner also executes the saved matching and maximum flow examples from [Verifying results](Sources/Graphs/Graphs.docc/Concepts/VerifyingResults.md) as a Core client and checks their output. Run `Verification/test-snippets` to check the runner itself without compiling Swift.

Write runnable examples as SwiftPM snippets in `Snippets/`. Run one with `swift run QuickStart`. Embed it in DocC with `@Snippet(path: "Graphs/Snippets/QuickStart")` and link to the Swift source from the README. Use `precondition` for expected results. SwiftPM also builds snippets with traits disabled, so use the package trait name in a compiler guard and hide the guard from readers with `// snippet.hide` and `// snippet.show` (see [FastestTrip](Snippets/FastestTrip.swift)).

After [building the DocC archive](.github/workflows/docc.yml), run `Verification/check-rendered-examples docs "$(Verification/modules-path)"`. Each standalone listing starts with `import Graphs`. The checker compiles up to four distinct listings at a time and reports errors at every location where the example appears. Listings that import GraphFields receive a syntax check. Run `Verification/test-rendered-examples` to test the checker without building DocC.

The documentation workflow runs both Getting Started programs against the checkout and the release in the installation instructions. For a PR targeting another branch, CI runs the same check when the README, either program, the guide, a package manifest or the check itself changes. Run `Verification/check-getting-started .` for the current tree. To test what readers install, replace `.` with the path to a checkout of the documented release. The examples still come from your working tree.

Define new domain terms in the [glossary](GLOSSARY.md) when they clarify how callers talk about the library.

---

## Benchmarks

Include benchmark results for performance-sensitive changes. The [benchmark guide](Benchmarks/README.md) covers running the standalone package and comparing baselines.

---

## Changelog

Add an entry under `## Unreleased` in [CHANGELOG.md](CHANGELOG.md) when a change affects people who use the library. Leave out tests, CI and refactoring. The release notes list every merged PR anyway. Add the heading above the newest version if a release just renamed it.

- Say what callers can do now, or what they have to change. Choose from **Changed**, **Added**, **Fixed** and **Performance**.
- Put the entry next to related ones instead of at the end of the list. GitHub reports a conflict when two PRs add a line in the same place. To resolve it, merge `main` locally, where [.gitattributes](.gitattributes) keeps both lines. Keep one heading for each category and group its entries together. The release check catches repeated categories and duplicate entries, including indented lines, within the unreleased and newest sections.
- Write full URLs, because the release notes repeat the text outside the repository. Use `###` or smaller headings.

If a release comes out while your PR is open, your entry can merge into the released version without a conflict. The changelog check then fails, and you move the entry back under `## Unreleased`.

---

## Releases

To release, name the unreleased changes in a commit on `main`:

```bash
python3 .github/release/changelog.py name 0.13.0 --title "Faster routes"
```

This moves the entries in [CHANGELOG.md](CHANGELOG.md) under the version and updates the installation instructions. The headline is optional, and versions have no `v` prefix. When the commit lands, the [Release workflow](https://github.com/tevelee/swift-graphs/actions/workflows/release.yml)

1. checks clients and public declarations against the latest published release with the [source compatibility workflow](.github/workflows/source-compatibility.yml),
2. tags the checked commit if the comparison succeeds,
3. publishes a GitHub release with the entries and the merged PRs,
4. compares benchmarks with the previous release.

The Documentation workflow publishes the website with the new version.

No other change to the changelog releases anything. Text above the first category, such as an example or upgrade notes, opens the release notes.

If you can't make a commit, run the workflow on GitHub with the version. It checks the selected revision of `main`, then updates only the changelog and installation guides for the release commit. If `main` advances before the push, start a new run to check the new revision. A dry run skips the compatibility comparison and only shows the notes in the run's summary.

If a run fails after pushing the tag, rerun it. The workflow reuses the tag only when its files match the checked candidate, including the generated release notes in the changelog.

---

## Reporting bugs and requesting features

- **Bugs:** use the [Bug report](.github/ISSUE_TEMPLATE/bug_report.yml) template — include a minimal reproduction.
- **Features / algorithms:** use the [Feature request](.github/ISSUE_TEMPLATE/feature_request.yml) template — checking against the [BGL feature list](https://www.boost.org/doc/libs/1_89_0/libs/graph/doc/table_of_contents.html) first is helpful.
- **Questions:** use [GitHub Discussions](https://github.com/tevelee/swift-graphs/discussions) rather than issues.
- **Security vulnerabilities:** see [SECURITY.md](SECURITY.md) — do not open a public issue.

---

## Changing public API

The [stability policy](Sources/Graphs/Graphs.docc/Stability.md) describes what a minor release can change.

Before 1.0, rename or remove a declaration outright, without a deprecated alias. Add an entry to the [migration guide](Sources/Graphs/Graphs.docc/Migration.md) and review the change in the [compatibility register](Verification/Compatibility/README.md).

From 1.0 on, replace a public declaration in steps:

1. Add the new declaration.
2. Keep the old one with `@available(*, deprecated, renamed: "newName")`, or `message:` when the call needs more than a new name. For a type, add a deprecated `typealias`.
3. Add an entry to the [migration guide](Sources/Graphs/Graphs.docc/Migration.md).
4. Leave the removal for the next major release.

The [source compatibility check](Verification/Compatibility/README.md) shows whether a change needs a review. Dropping a Swift version is a minor release. Update the manifest, the CI matrix and [Getting Started](Sources/Graphs/Graphs.docc/GettingStarted.md) together.

---

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md). By participating you agree to abide by its terms.
