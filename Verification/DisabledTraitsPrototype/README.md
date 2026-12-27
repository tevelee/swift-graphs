# How much of DisabledTraits can we generate?

This experiment uses the repository's API comparison and SwiftSyntax. It leaves the library and CI untouched. The scratch package combines generated declarations with copies of the handwritten remainder.

## Results

Measured on `53dc65f99` with Apple Swift 6.3.3 on macOS. The denominator is all 430 explicit public functions in the 13 files, including protocol witnesses. It excludes types, properties, initializers and type aliases.

| Rules | Existing functions replaced | Static functions replaced | Same declaration tokens | Extra overloads |
| --- | ---: | ---: | ---: | ---: |
| Graph operations and direct factories | 205 / 430 | 127 / 235 | 94 | 10 |
| Also handle fixed costs, search and adapters | 269 / 430 | 191 / 235 | 103 | 10 |

The additional 64 replacements come from two fixed cost types (`Dial` and `BidirectionalBreadthFirstSearch`), two search stand-ins for each weighted search factory, and factories returning concrete strategies, including `RepeatedSingleSource`. The expanded version generates 141 direct factories, 81 operations, 24 search factories and 23 adapter factories. It replaces 102 of the 130 functions in `DisabledPathfinding.swift` alone.

Both variants matched the 385 Core errors from compiling [TraitMessagesTests](../../Tests/GraphsPublicInterfaceTests/TraitMessagesTests.swift) with its unavailable annotations removed. This comparison checks line, column and error text. Both also produced the expected trait message on all ten [extra calls](Probes.swift). The original Core build named the trait only on the strongly connected components call, via an inherited overload. The ten calls compile with Full.

The expanded variant passed the repository's compiler probes and the unmodified trait examples in Core, GridGraph alone, default and Full. Core, default and Full had zero public declaration changes and zero API digester diagnostics. Unavailable declarations are generally absent from the symbol graphs, so the call-site checks are essential.

## Which signature differences matter?

Swift agrees on the callable type, effective generic requirements, default arguments and overload priority of **141 of the 269** candidates. That includes 103 token matches and 38 equivalent spellings. The following groups partition the other 166 token comparisons, relative to the handwritten declarations.

| Difference | Count | Example |
| --- | ---: | --- |
| Generic parameter names alone | 14 | `Weight` becomes `EdgeWeight` on a Dijkstra factory. |
| Equivalent requirements after normalization | 24 | `longestPathSubgraph` moves `EdgeDescriptor: Hashable` to the extension. |
| Only `@_disfavoredOverload` changes | 55 | 53 add the attribute and two drop it. |
| Stricter requirements | 60 | `ConnectedComponentsAlgorithm.dfs()` adds `VertexListGraph`. |
| Looser requirements | 10 | Eight A* overloads lose `FScore: Comparable`. Two Hungarian factories lose `Numeric` and `Comparable` on their cost. |
| Changed stand-in type | 3 | Both `bidirectionalDijkstra` factories and `idaStar(heuristic:)` use the weight's `Distance` in place of the weight itself. |

The last three groups include 37 declarations that also change overload priority. The two bidirectional Dijkstra factories also tighten requirements. Default arguments matched throughout.

[normalize.py](normalize.py) type-checks each version of DisabledTraits in Core with the other Graphs sources. The compiler canonicalizes generic parameters and requirements, including those implied by conditional conformances. Where the type stays the same and requirements differ, the script tests implication in both directions with generic Swift callers. This distinguishes stricter requirements from redundant ones. These are source-level comparisons. Moving constraints between a method and extension can still change its symbol identifier.

[selections.py](selections.py) compares resolved references in [TraitMessagesTests](../../Tests/GraphsPublicInterfaceTests/TraitMessagesTests.swift#L71). Changing only the 55 priority attributes in the handwritten version switched seven calls from factories on `SingleSourceShortestPathAlgorithm` to factories on `AllShortestPathsAlgorithm`. The affected factories are `dial`, `dijkstra`, `uniformCostSearch` and `zeroOneBFS`. Restoring those priorities on the generated version reversed all seven switches. The one remaining switch used the extra `BidirectionalGraph.stronglyConnectedComponents()` declaration outside the 269 replacements. The errors still match because the competing factories name the same trait.

## Do the 60 stricter stand-ins need relaxing?

**None of the 60 needed relaxation for a call accepted by Full.** The previous comparison used the handwritten stand-ins as its baseline. For caller compatibility the relevant baseline is the enabled API.

[enabled.py](enabled.py) compares the compiler's effective requirements on the free generic parameters after removing the concrete strategy binding. It builds one generic client per declaration using only the requirements inferred in Full. All 60 calls compiled in Full and produced the expected trait diagnostic in generated Core. The compiler selected the intended protocol extension in both builds.

For 55 declarations the requirements match exactly. Five generated factories still accept a broader range of types. Swift infers the following requirements in Full from the concrete strategy that the stand-in replaces.

| Factory | Additional requirement in Full |
| --- | --- |
| `barabasiAlbert(edgesPerVertex:)` | The graph conforms to `BidirectionalGraph`. |
| `prim()` and `prim(weight:)` | The edge descriptor conforms to `Equatable`. |
| `ShortestPathAlgorithm.bellmanFord()` and `bellmanFord(weight:)` | The stored or supplied weight conforms to `Comparable`. |

Keep the enabled requirements by default. A relaxation needs an example where a valid enabled call loses its trait diagnostic. Overload priority remains a separate question.

## Limits

These counts measure declarations and the calls exercised by this client. They do not establish that every signature change breaks a call. An unconstrained generic weight passed to `shortestPath(from:to:weight:)` used to trigger the Pathfinding hint. Both generated variants require `NonnegativeWeight` first, just like Full. That call is invalid even with Pathfinding enabled.

The experiment handles single guards for seven traits. It relies on existing conditional conformances, placeholder types and witnesses. It leaves combinations of traits, most nested strategies, routing, graph types, derived graph views and serialization to handwritten code. It recognizes the current source spelling of guards and some constraints. Grouping by trait, receiver, selector and overload count is sufficient for the experiment but cannot establish full signature equivalence.

Start with the 141 matching declarations and the nine improved calls. Preserving the existing overload priorities would raise the matching count to 196. Use the enabled API as the baseline for the 60 stricter declarations. Review the ten looser declarations and three changed types separately.

## Reproduce

Run from the root of this prototype worktree with SwiftSyntax and SwiftParser available in the toolchain's host libraries. The first run builds Core and Full. Use a fresh worktree after changing the base revision or toolchain because the experiment reuses snapshots in `.build/study`.

```bash
Verification/DisabledTraitsPrototype/run --basic
Verification/DisabledTraitsPrototype/run
Verification/DisabledTraitsPrototype/run --verify
python3 -B Verification/DisabledTraitsPrototype/normalize.py --calls
python3 -B Verification/DisabledTraitsPrototype/enabled.py
```

The verification command checks the expanded version. Add `--basic` to verify the smaller variant. The normalization command analyzes the most recent generated output using the Swift 6.3 compiler's diagnostic and AST formats. Omit `--calls` to skip the four client builds. The final command runs the enabled API comparison against the normalized output. Each run replaces the previous output under `.build/study`.

- `DisabledTraits/Generated.swift` contains the generated extensions. The other scratch files retain the handwritten remainder, including empty extensions.
- `audit.tsv` lists the rule, trait, receiver, selector and enabled source file. Extra candidates are marked `new`.
- `review.tsv` lists replacements that differ from the handwritten declarations.
- `gaps.tsv` lists Core-to-Full graph method and strategy factory overloads outside generation. These include methods already annotated in place. The API reporter uses protocol refinements, so this inventory has a different scope from the folder counts.
- `before.errors`, `after.errors` and `probes-*.errors` record Core diagnostics after verification.
- `normalized.tsv` classifies each token difference and includes both declarations and their canonical requirements. `implications.swift` contains the intentionally failing directional checks.
- `selections.tsv` shows each changed client reference across the four builds.
- `enabled.tsv` compares the stricter declarations with Full. `enabled-calls.swift` and `disabled-calls.swift` contain the generic probes.
