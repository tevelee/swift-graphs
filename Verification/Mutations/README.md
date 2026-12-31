# Does a test notice the wrong answer?

Run `Verification/Mutations/run --output detection.json` from the repository root with Swift 6.3 and Python 3.
The [workflow](../../.github/workflows/mutations.yml) keeps a report per revision for 30 days.
Compare the same fault IDs across runs. Adding a new ID changes the denominator.

The [catalog](faults.json) describes deliberate changes to the library.
The runner copies the library, tests and package manifests to temporary storage
and builds all the switches once. [Snippet verification](../check-snippets) builds
the examples separately. Use Swift Testing functions as detectors. The runner
disables XCTest during compilation, discovery and replay. The temporary
Debug build keeps assertions enabled and treats warnings as errors. It skips
debugger symbols on all platforms and source indexing on macOS. Linux SwiftPM
uses the index store for test discovery. SwiftPM lists the property witnesses.
Each replay launches the Linux test executable or the macOS SwiftPM testing
helper directly when available.
Other layouts use `swift test --skip-build`. A failed replay is never retried
through a different launcher.
A control run requires every selected test to pass. Each subsequent process enables exactly one switch.
A named Swift Testing failure in the test report detects a fault. A passing run means it survived.
Missing tests, build errors, crashes and timeouts fail the check without scoring a detection.
The working tree and the distributed library never contain the switches.

| Fault | Evidence to require |
| --- | --- |
| Replace a longer chain when rebuilding a supplied order | A join waits for the longest incoming chain even if the last predecessor belongs to an earlier generation. |
| Overwrite a level when prioritized Kahn releases a join | Priority changes readiness order while preserving the earliest generation of every vertex. |
| Overwrite a level on a DFS cross edge | A later cross edge from a shorter branch cannot advance the join. |
| Keep the first eligible predecessor | A diamond joins below both branches with the entry as its immediate dominator. |
| Stop dominator refinement after one pass | A back edge can bypass the first provisional parent. |
| Only retain roots supplied as entries | An independently reachable terminal join forms a singleton tree. |
| Return a count that cancelled while reading a filter | The product discards the entire degree, including earlier contributions. |
| Keep the first half of a cancelled undirected degree | Neither direction reports a partial count when reading the other end cancels. |
| Open the right tensor row before finding a left move | An empty product row leaves the single-pass right input available to a later pair. |
| Read another left neighbor after finding no right endpoints | A complete empty scan needs only the first usable left move. |
| Keep old discovery labels in a bidirectional traversal | Every vertex receives a fresh label even when the map starts full. |
| Start union-find labels at one | Component numbers start at zero and increase in vertex listing order. |
| Ignore edges to finished vertices still on the Tarjan stack | A cross edge to a finished sibling can close a cycle through their common ancestor. |
| Keep the first assignment of a repeated vertex | Membership resolves to the last containing group, including across empty groups. |
| Repeat the first crossing edge in a quotient | Each ordered pair of groups retains the original edge descriptors in incidence order, including parallel edges. |
| Stop scanning at an unassigned source | A later group can still contribute crossing edges. |
| Stop a row at an unassigned target | A later edge in the same row can still reach another group. |
| Drop a parallel incidence while indexing incoming edges | Reverse traversal retains each distinct edge. |
| Drop the prefix consumed by a successful lookup | A later traversal still sees the first parallel occurrence without reopening the row. |
| Resolve endpoints again after a nested lookup | The outer query skips endpoints completed while it was waiting for a destination. |
| Truncate a longer nested scan at the outer match | A later query can read the entire completed prefix without asking the source again. |
| Recheck all vertex rules after each edge filter | Endpoint queries and listings check each vertex rule at most once per endpoint. |
| Keep the outgoing orientation on incoming replay | Each incoming incidence points toward the queried vertex, including both ends of a loop. |
| Discard the outgoing rows of a saved predecessor subgraph | Every optimal edge leading to the requested target stays visible without reopening the source. |
| List saved edges in traversal order | Searching a saved selection again keeps its original edge order, even after sorting its outgoing rows. |
| Discard paired rows when reversing a filter | Saving a second search through the reversed result preserves all shortest routes without reopening the original rows. |
| Leave forward edges in predecessor order | A chain with several forward steps keeps the edges in travel order. |
| Prepend a backward edge to the route | Each backward step follows the meeting vertex and connects consecutive vertices. |
| Publish tentative costs on interruption | Only settled distances and predecessors remain. |
| Keep a tentative predecessor on interruption | Pending vertices have no incoming edge in the saved row. |
| Stop at a cost limit before a zero-cost continuation | A free edge can still reach another vertex. |
| Keep a stale predecessor after a cheaper relaxation | The saved route and its cost agree. |
| Keep only the first predecessor on tied longest paths | The critical subgraph includes every optimal edge and counts all tied routes. |
| Omit an isolated vertex when writing JSON | The decoded vertex list includes the isolate. |
| Attribute every improved label to the first root | A cheaper route from another root retains its own origin, cost and predecessor chain. |
| Restart an incremental search | Observers see each expansion once across requests. |
| Reopen the original rows when listing a memoized induced subgraph | Listing keeps selection order while traversal and endpoint lookup use sorted rows. |
| Drain a selected row on its first listing request | One visible edge takes one pull when the first incidence is internal. Traversal and a paused iterator share the remaining input. |
| Lose the original listing when filtering sorted rows | Enumeration preserves selection order while traversal follows the comparator, even if a filter splits a pair. |
| Reopen selected rows during directed cycle confirmation | Union-find reports the DFS back edge without reading beyond the closing incidence. |
| Let a tie-breaker override the weight of a link | A cheaper parallel link wins even when the tie-breaker prefers the expensive link. |
| Return a valid but smaller matching | The verifier rejects a matching with an augmenting path. |
| Reopen selected rows after counting tree edges | The root still reaches both children when each outgoing row can be read only once. |
| Leave traversal directions unchanged after reversing a selection | The listing stays in selection order while traversal swaps incoming and outgoing rows. |
| Reuse one directed input for both sides of a reversed selection | The listing shares the original outgoing row with incoming traversal. The reverse route reads the independent incoming row. |
| Drain the inner row before returning its first selected edge | A paused listing shares its prefix with lookup and resumes even after inner eviction. |
| Return a vertex whose predicate cancelled | Both live and retained listings end before that vertex. |
| Publish an interrupted transition | Streaming and memoized rows discard the step that cancelled. |
| Reopen an expanded row for endpoint lookup | Lookup and traversal share one read and return the first parallel step to the requested state. |
| Forget an interrupted incoming filter | Retrying returns every selected edge in input order after opening the source once. |
| Skip replay of the filter beneath a selection | Retry recovers the original prefix even if lookup caused the interruption. |
| Reopen the vertex list to find roots | Directed forests retain every root and isolate in listing order. |
| Discard a return edge during DFS | Undirected indexes keep paths in both directions after consuming every row once. |
| Discard the filter input when sorting a reversed row | Sorting after cancellation includes earlier matches in the requested order. |
| Forget a sort before reversal | An incoming retry preserves the earlier sort and never runs the outer comparator. |
| Leave an interrupted row only in the inner cache | Evicting a vertex from the inner cache leaves the original input available to the outer retry. |
| Delegate derived adjacency entirely to an inner cache | The outer cache can still supply both the edges and their destinations after inner eviction or invalidation. |
| Keep the incoming row when evicting both directions | Reading the evicted vertex again must load a fresh incoming row, even during the outgoing edge’s release. |
| Skip the second search for an endpoint row after a nested miss | If the original row survived, its completed lookup makes it more recent than the row just loaded. |
| Leave a surviving traversal row at its old position | The next eviction preserves the row whose traversal finished last. |
| Let an invalidated read refill a property map | A miss invalidated during its own lookup cannot evict a completed entry. |
| Regenerate a mirrored binary row | Position, traversal and endpoint queries use one child pair per cached vertex. |
| Ignore backward arcs in a minimum-cost flow search | Reassign a job when keeping the first assignment would cost more. |
| Push up to the original demand on every path | A second path carries only the remaining demand. |
| Keep a planner override after restoration | Both planners can use the original edge again. |
| Accumulate rounded costs backward in D* Lite | The distance matches the sum in travel order. |
| Discard the rows captured by transitive reduction | The view exposes the cover edges without reopening a single-pass source. |
| Publish a search row after cancellation | Distance and saved path iterators expose only the rows completed before cancellation. |
| Resume a cancelled BFS, DFS or Dijkstra search (three faults) | A new task cannot take another visit from the same iterator. |
| Resume a cancelled distance or path row iterator | Later calls cannot open another source or emit search events. |
| Retain the vertex cursor after a filter stops | The interrupted iterator stays empty and makes no further predicate calls. |
| Trust every matching that covers the left partition | Removing a selected edge invalidates the saved answer even if the same endpoints still have another offer. |
| Accept a cut with capacity above the saved flow value | A feasible flow needs a separating cut with equal capacity to prove optimality. |

The [saved result checks](../../Tests/GraphsPropertyTests/SavedResultProperties.swift)
construct answers without running the solvers. For two vertices per side, they compare
every disjoint selection against every subset of the eight directed offers and check
the returned vertex cover. For a direct route and a two-edge detour, they vary each
capacity and each sent amount from zero through two, the claimed total from zero
through four, and the side of the cut containing the intermediate vertex.

The [iterator check](../../Tests/GraphsPropertyTests/IteratorExhaustionProperties.swift)
interrupts each possible prefix, including the empty and complete prefixes.
It shares a cursor with a cancelled task, then asks for another element in the
original task. Both reads must return nil. A fresh iterator must still produce
the full count. The input vertices determine the row and filter counts, and
hop counts from the input arcs determine how many vertices each search reaches.
The check covers every directed graph with optional loops through two vertices,
or three with `EXHAUSTIVE=full`.

The [bidirectional checks](../../Tests/GraphsPropertyTests/ExhaustiveProperties.swift)
compare BFS and unit-cost Dijkstra with hop counts computed from the input arcs
for every source and destination. Reordering edges preserves the total cost,
so the checks also verify each original edge against its two vertices.

The [row check](../../Tests/GraphsPropertyTests/RowCancellationProperties.swift)
counts reachable vertices from each source using the input arcs. Their cumulative
counts tell us when each breadth-first search finishes. Cancelling on the last
vertex of a search must still suppress its row, while leaving earlier rows intact.

The [reduction check](../../Tests/GraphsPropertyTests/ExhaustiveProperties.swift)
computes reachability directly from the input arcs. A direct edge from *u* to *v*
is essential exactly when no third vertex is reachable from *u* and can reach *v*.
The check compares each row in order, preserving equal parallel descriptors,
and rejects cyclic inputs.

The [planner checks](../../Tests/GraphsPropertyTests/PlannerProperties.swift)
enumerate loopless routes after each batch of edits, retaining the original
edge IDs. The restoration example shrinks to one zero-cost edge changed to
one and restored before the next query. The rounding example shrinks to
three edges costing 0.1, 0.2 and 2 in travel order. Forward addition gives
2.3, while starting at the goal gives 2.3000000000000003.

The [assignment check](../../Tests/GraphsPropertyTests/MinimumCostFlowProperties.swift)
tries every two-by-two matrix with unit costs from −1 through 2. One unit costs
the cheapest entry. Two units cost the cheaper of the two complete assignments.
For 1.5 units, averaging those solutions gives the optimum. In half-units the
capacities and demand are integers, so an integral optimum exists. Any three
half-units must include two on distinct workers and distinct jobs. Those two
form a complete assignment, and the third costs at least the cheapest entry.
The check accepts any assignment tied for the lowest cost.

The [row recency model](../../Tests/GraphsPropertyTests/RowRecencyProperties.swift)
keeps a list ordered by last use. For capacities one through four it tries
each initial occupancy, each retained key and a nested hit or miss while
hashing that key. A control hit counts the hash calls so each can trigger
the nested read in turn. Traversals also exercise each successful key
comparison. The model checks which rows the source must supply after
traversals and endpoint lookups, with and without invalidation.

The same model checks all 7,776 sequences of five incoming or outgoing
reads on three vertices at capacities one and two. Each direction loads
separately, but a hit refreshes the whole vertex and eviction drops both rows.

The [view checks](../../Tests/GraphsPropertyTests/CompositionCancellationProperties.swift)
enumerate every acceptance mask on four inputs. They cancel before iteration,
inside each callback in turn, or never. The cancelling callback counts as a
read. Only earlier matches may appear in the result. The
[cache model](../../Tests/GraphsPropertyTests/NestedCacheProperties.swift)
uses independent versions for each key to decide whether a read may populate the cache.

The [nested lookup check](../../Tests/GraphsPropertyTests/NestedLookupProperties.swift)
enumerates all five-edge rows over three destinations. It interrupts each
reachable endpoint read with a second lookup in both orientations. The
first occurrence of each destination determines the expected edge and
the two prefixes. Only the endpoint being resolved can be requested twice.

A passing run covers these fault and witness pairs only. The broader
[property tests](../../PropertyTesting/README.md) and [independent verification](../Overview.md)
look for previously unknown failures.

When a source anchor drifts, update it to reproduce the same defect and confirm the failing assertion.
Use a new ID if the behavior changes. For a new case, add a small deterministic regression, select
its full name from `swift test list --enable-all-traits`, and put exactly one `FAULT` condition in
the replacement.

A catalog name such as `Module.Suite/check` selects `check()` only. Keep the labels
for parameterized tests, for example `Module.Suite/check(_:size:)`. Each selected
signature must appear once in the test report. Duplicate or skipped cases make
the run inconclusive, even if another case failed. Check the classifier with `python3 -B Verification/Mutations/test-run`.

## Replaying property witnesses

When `Verification/Mutations/property-witnesses.tsv` is present, CI also checks
each fault against its recorded property. Run the same check locally with

```sh
Verification/Mutations/run --output detection.json \
  --property-witnesses Verification/Mutations/property-witnesses.tsv
```

The tab-separated columns are `fault`, `property` and `seed`. Give each fault
exactly one row. The property name must identify one parameterless test in
`GraphsPropertyTests`. Use a dash for deterministic enumeration or the saved
base64 seed for a generated example. Each row runs in isolation with the switch
off and then on, so two faults can exercise the same property with different inputs.

PropertyBased records an issue even when a fixed input passes. That issue alone
confirms the control or identifies a surviving fault. Detection requires a
failing check and the counterexample from the replay. An ignored seed, a new
random seed suggestion or a failing control makes the run inconclusive.

The report keeps the ordinary test count in `detected` and the property count in
`property_detected`. Both must equal `total` for the combined check to pass.
Each fault lists its property signature, seed (`null` for enumeration) and outcome.
