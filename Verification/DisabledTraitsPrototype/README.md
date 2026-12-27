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

## Limits

The 269 replacements are candidates. Only 103 match the previous function and extension tokens after ignoring trivia and function bodies. The comparison retains generic parameter names, constraints and overload attributes. The other 166 need review. For example, an unconstrained generic weight passed to `shortestPath(from:to:weight:)` used to trigger the Pathfinding hint. Both generated variants require `NonnegativeWeight` first, just like Full. That call is invalid even with Pathfinding enabled.

The experiment handles single guards for seven traits. It relies on existing conditional conformances, placeholder types and witnesses. It leaves combinations of traits, most nested strategies, routing, graph types, derived graph views and serialization to handwritten code. It recognizes the current source spelling of guards and some constraints. Grouping by trait, receiver, selector and overload count is sufficient for the experiment but cannot establish full signature equivalence.

Start with the exact matches and the nine improved calls. Keep the remaining declarations handwritten until their stricter constraints and overload choices have been reviewed.

## Reproduce

Run from the root of this prototype worktree with SwiftSyntax and SwiftParser available in the toolchain's host libraries. The first run builds Core and Full. Use a fresh worktree after changing the base revision or toolchain because the experiment reuses snapshots in `.build/study`.

```bash
Verification/DisabledTraitsPrototype/run --basic
Verification/DisabledTraitsPrototype/run
Verification/DisabledTraitsPrototype/run --verify
```

The last command checks the expanded version. Add `--basic` to verify the smaller variant. Each run replaces the previous output under `.build/study`.

- `DisabledTraits/Generated.swift` contains the generated extensions. The other scratch files retain the handwritten remainder, including empty extensions.
- `audit.tsv` lists the rule, trait, receiver, selector and enabled source file. Extra candidates are marked `new`.
- `review.tsv` lists replacements that differ from the handwritten declarations.
- `gaps.tsv` lists Core-to-Full graph method and strategy factory overloads outside generation. These include methods already annotated in place. The API reporter uses protocol refinements, so this inventory has a different scope from the folder counts.
- `before.errors`, `after.errors` and `probes-*.errors` record Core diagnostics after verification.
