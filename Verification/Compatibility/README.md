# Source compatibility with a published version

The **Source stability** CI check compares the proposed merge with the latest stable GitHub release. The [workflow](../../.github/workflows/source-compatibility.yml) resolves the release tag once and checks out its exact commit for every job. A missing release, unavailable tag, failed build or failed API extraction fails the check. The advisory PR report still compares the proposed merge with the PR base.

## Run locally

From the repository root, with the published tag fetched, use a separate checkout for the release. The API comparison and the client run on macOS and Linux. On macOS, the release check also compares declarations that require Apple’s `simd` module and, for releases that include it, the `GraphsSwiftUI` library. CI runs the macOS comparison on pull requests that change Swift sources under `Sources/GraphsSwiftUI` or a package manifest, on pushes to `main` and on manual runs. Other pull requests that need a comparison use Linux for `Graphs`. The client logs used by both declaration jobs come from Linux. Run the command below on macOS to exercise the SwiftUI client locally.

The release report prefixes diagram declarations and diagnostics with `GraphsSwiftUI`. For example, removing a method on `GraphsSwiftUI.GraphDiagram` requires its own review even if a type in `Graphs` has the same method.

```bash
tag=$(gh api repos/tevelee/swift-graphs/releases/latest --jq .tag_name)
work=$(mktemp -d)
git worktree add --detach "$work/published" "refs/tags/$tag"
python3 -B .github/api-diff/release.py "$tag" "$work/published" --report "$work/changes.json"
git worktree remove "$work/published"
```

The comparison runs the Core, default and Full clients before comparing declarations. To run just one configuration on macOS or Linux, use `Verification/Compatibility/check-clients "$work/published" . default` or replace `default` with `core` or `full` while the release checkout exists.

The [client package](Client/Sources/Client) runs twice in isolated directories. Both runs use the same calls. Only the names of some types differ, and [ReleasedNames.swift](Client/Sources/Client/ReleasedNames.swift) gives the release those names with type aliases. `check-clients` defines the version, such as `RELEASED_0_12_0`, for the release alone, so the names of one release never reach the next. The calls include a generic incidence graph, a search strategy, a mutable property map, contextual factory calls and checks on the returned values. It imports the public Graphs product. Swift 5.9, 5.10, 6.0 and 6.1 use the original unpartitioned API. Swift 6.2 and 6.3 each run Core, default and Full configurations.

The [log checker](verified-clients.awk) requires each baseline check once per
package. Additional checks may land independently but must finish on both
sides. Order does not matter. Add permanent checks to the required list for
their configuration. Both the runner and the declaration report use these rules.

Every compiler job checks that both executables finish with the requested
configuration. For example, a Core comparison must end with `Core client passed`
on both sides. A successful default build cannot stand in for Core. Set
`CLIENT_RESULTS` to a directory to keep the logs from successful comparisons. Each run clears
the previous pair for its configuration. Both packages must be in separate
directories and both clients must exit successfully with the expected marker
before the runner saves either log. Failed runs still print their output.

The release's half of each comparison never changes, so CI reuses it. Set
`SAVED_RELEASE_LOG` to a file to save the release client's log after a successful
comparison and to skip that client from then on. Pass `--baselines DIRECTORY KEY` to
`release.py` to do the same for the release's API snapshots. The caller must use a new
file or key when the release, compiler, traits, client sources or comparison tools
change. The proposed version is always built and checked.

PRs can read only the results that `main` or an earlier run of the same PR saved. That
is why `main` compares declarations on Linux as well as macOS.

The Core client requests an empty set of dependency traits. It exercises BFS,
iterative deepening, graph properties and custom conformances without Pathfinding
or Connectivity. It also checks the single-source search result type on
`DisabledAlgorithm`. That conformance exists only when Pathfinding is disabled,
so a build that accidentally enables the defaults fails this check.

[Graph capabilities](Client/Sources/Client/GraphCapabilities.swift) checks the
disabled ordering strategy in Core and default builds. Both versions accept
a graph that can list incoming edges. The new conformance also accepts
an outgoing-only graph, so a call to `.sequential(orderUsing: .sorted(by: <))`
can point to the Analysis trait on either graph.

[Adjacency storage](Client/Sources/Client/AdjacencyStorage.swift) passes the
indexed ordered store through a generic `EdgeStorage` constraint and assigns
the result to both `AdjacencyList` and its explicit four-store type. It checks
that removing a vertex leaves the original incoming row intact in a copy.

[Strategy names](Client/Sources/Client/StrategyNames.swift) spells out the types
that factories and searches return. Each strategy has the name of its factory,
and the sequence of a search adds `Visits` to it. A run over a graph and the
strategy that makes it must find the same distance.

[Labeled edges](Client/Sources/Client/LabeledEdges.swift) adds batches of
named modules as statements and inside a closure that returns nothing. Both
keep compiling now that `addEdges(providing:edges:)` returns the vertices.

The [custom binary graph](Client/Sources/Client/CustomGraph.swift) supplies
left and right edges separately. An in-order traversal through a cancellable
view checks that a right-only root still comes before its descendants.

[Composed views](Client/Sources/Client/ComposedViews.swift) checks whether
a generic caller can still look up an edge and read both incidence rows after
filtering, inducing, reversing, ordering and memoizing an undirected view.
The caller uses the original road weights to verify lookup order and matches
parallel and reciprocal edges by identity before and after cache invalidation.

[Bound routes](Client/Sources/Client/BoundRoutes.swift) projects a saved BFS
result into an indexed tree and a mutable predecessor graph. Both retain the
original route's edges. Removing the intermediate stop from the copy leaves
the tree and saved route intact. The same generic caller runs on the original
graph and its task-cancellable view.

The same client saves key paths to both shortest-path maps and reads the
labels through a generic `PropertyMap` parameter. It checks a finite distance,
a missing destination, the source and the final predecessor edge.

[Memoized rows](Client/Sources/Client/MemoizedRows.swift) follows two
parallel roads through a reversed directed view. The client opens a faster
road and then closes both roads. After invalidating the availability map
and the view, it checks that copies agree on incoming and outgoing edges
and that lookup picks the fastest open road or returns `nil`.

[Graph properties](Client/Sources/Client/main.swift) reads the number of colors in a
coloring and the size of a largest clique in ways that compile with both
releases. This covers the removal of `chromaticNumber` and `maximalCliqueSize`.

[Factory references](Client/Sources/Client/FactoryReferences.swift) saves
`Dijkstra<Network, Weight>.dijkstra` as a function without specifying a
type. The same function creates a unit-cost search and a stored-cost search
with different answers. The client binds other factory references without
argument labels, including adapters for traversals, tied paths and all pairs.
For Dial, 0–1 BFS and routing, it calls the saved functions with explicit
weights to catch a change in the inferred argument list. For all-pairs queries,
the saved Dial factory finds the two-edge route of cost five. The saved 0–1 BFS
factory assigns unit weights and finds the direct edge in one hop. It also checks
that saving the Dial and 0–1 BFS factories for a graph storing `UInt8` still
selects the versions that accept an explicit cost.

[Observed routes](Client/Sources/Client/ObservedRoutes.swift) passes observed
BFS through a generic function in every configuration. It checks when
multi-source visits start and which root owns each route. The client reads a
settled distance, origin and predecessor, then resumes the search through a path
map. BFS chooses the one-hop route to the junction. With Pathfinding enabled,
Dijkstra, uniform-cost search, Dial and 0–1 BFS choose two zero-cost edges from
another root. The client also checks Johnson’s distances, paths and per-source
events.

[Observed distances](Client/Sources/Client/ObservedDistances.swift) checks a
client-defined conditional conformance for point queries and a generic helper
that returns the base strategy’s distance type. The same observed strategy
produces sparse distance rows, saved path rows and a complete table through
`distanceRows(using:)`, `shortestPathRows(using:)` and `shortestPathsForAllPairs(repeating:)`. At a sink, the saved row and the repeated table both record
infinite distances to the other vertices. The sparse row omits them. Core checks
BFS hop counts. The default and Full clients check Dijkstra costs. The default
client also names the observed BFS and Dijkstra distance types directly.
Full compares the last anytime A* solution with the Dijkstra row.

[Saved ties](Client/Sources/Client/SavedTies.swift) passes an observed strategy
through a generic function that names the saved result and its lazy path
sequence. Two readers must enumerate the same routes without repeating the
search. Parallel edges give BFS three distinct two-hop routes. With Pathfinding
enabled, Dijkstra also finds three routes that cross between the intermediate
vertices at zero cost. No route may repeat a vertex.

[Derived graphs](Client/Sources/Client/DerivedGraphs.swift) lists the steps of
a product by hand in every configuration. The default and Full clients compare
that route with the built-in products and check a complement and a state
expansion, which need the DerivedGraphs trait after 0.12.0.

[Planar graphs](Client/Sources/Client/PlanarGraphs.swift) runs a client's own
planarity strategy and reads a rotation system in every configuration. The
default and Full clients also check the built-in decision, embedding and
drawing, which need the Planarity trait after 0.12.0.

[Graph properties and tour factories](Client/Sources/Client/main.swift)
check Eulerian eligibility on an open trail in all configurations. The Full
client also constructs a path and cycle on a directed triangle. The release
adapter forwards these calls to the grouped methods in 0.14.0.

[Hamiltonian conditions](Client/Sources/Client/HamiltonianConditions.swift)
implements the Dirac and Ore protocols and runs the strategy directly in every
configuration. The Full client also checks the built-in conditions, which need
the Tours trait, and passes a search to `hasHamiltonianCycle(using:)`
and `hasHamiltonianPath(using:)`. The adapter uses the grouped methods in 0.14.0.

[Search routes](Client/Sources/Client/SearchRoutes.swift) reads how a search
reached a vertex. An optional variable accepts the predecessor of both releases.
Two overloads read the route, one for the pairs of 0.12.0 and one for a `GraphPath`.
A custom visit also saves `recordedPath(to:in:)` as a function and uses it to
read a route with hashable vertices in every trait configuration since 0.13.0.

[Vertex queries](Client/Sources/Client/VertexQueries.swift) asks an indexed tree
whether it contains a vertex and whether one is a leaf. It also makes
a color from a number, with a built-in palette and with one of its own.

[Query names](Client/Sources/Client/QueryNames.swift) asks for a coloring, cliques,
communities and a vertex order. Its own ordering strategy declares the requirement
under both names, which is how a strategy can serve 0.12.0 and later releases.

[Hop counts](Client/Sources/Client/HopCounts.swift) limits searches by hops and depth
and reads the depths back. Both releases accept literal limits and `Int(visit.depth())`.

[Priced flows](Client/Sources/Client/PricedFlows.swift) passes a minimum-cost flow
through a generic `Sendable` helper in all three configurations. It checks the
totals and the flow through a recorded edge and a missing edge.

[Minimum cuts](Client/Sources/Client/MinimumCuts.swift) runs a client's own
strategy in every configuration. The Full client compares it with Stoer–Wagner.

[Cost literals](Client/Sources/Client/CostLiterals.swift) adds and compares
costs with literals, and checks that a plain sum of numbers stays a number.

[Graph families](Client/Sources/Client/GraphFamilies.swift) builds every family
that says what it counts and checks the size of each.

[Scale-free graphs](Client/Sources/Client/ScaleFreeGraphs.swift) uses the default
density, which is the same under the old and the new parameter name. Each
vertex after the second must add two edges on both releases.

[Assignment objectives](Client/Sources/Client/AssignmentObjectives.swift) runs both
labeled Hungarian factories in Full. The least-cost and highest-scoring assignments
choose opposite shifts. The maximizing call also observes vertex examinations.
The client saves a reference to `MatchingResult.verify(in:)` under the original
`Hashable` constraint and checks the cover for the least-cost assignment.

[Observed flows](Client/Sources/Client/ObservedFlows.swift) uses the Full client
to pass all three maximum flow strategies through a generic helper. It checks
that a caller-owned property map agrees with the result on every edge, including
an unused edge. A minimum-cost flow on the same network reroutes half a unit.
The client checks the flow on the original edge and the running cost after
each augmentation.

[Optimization queries](Client/Sources/Client/OptimizationQueries.swift) takes
the graph type from each strategy. The Full client checks both maximum flow
overloads, minimum-cost flow, a global cut and the spanning tree edge stream
without repeating the graph capabilities in the generic helpers.

Each reviewed function ends with `print("Verified \(#function)")` after its assertions. A review counts only when that function finishes on **both** packages for every configuration named in the review. A Full-only call cannot cover the default build. CI reuses the Swift 6.3 client logs from the same workflow run. The report lists the functions that completed on both sides for each configuration.

The Swift 6.3 comparison collects symbol graph changes and API digester diagnostics for Core, default and Full. Download the `release-api-comparison-Linux` artifact for all additions, changes, removals and diagnostics. For each overload present in both symbol graphs, the comparison also reports a higher minimum platform version, an earlier obsoletion or a platform that loses the overload entirely. Deprecating a call or making it available on more versions does not narrow its availability. Added overloads can affect inference even when the digester is silent. Add the relevant downstream expression to the client.

When a published protocol gains a requirement, check that every existing
conformer can supply it. For example, a default for `vertexCount` restricted
to `Vertices: Collection` leaves graphs using `AnySequence` without a witness.
The comparison asks for review if every default has extra constraints or
if the unconstrained default covers fewer OS versions than the requirement.
For example, adding a requirement with a macOS 15 default can break an
existing macOS 13 conformer even if it never calls the new method. Giving
the requirement the same macOS 15 minimum avoids that gap.
Keep a conformer that uses the least specific supported types in the client.

For types defined in another module, the comparison reads extension blocks
to identify the type, the conditions on each conformance and its platform
availability. For example, raising the minimum macOS version for
`UInt16: NonnegativeWeight` can break a generic distance query even if the
query itself stays unchanged.

Swift can omit platform and actor restrictions on conformances of types
defined in the same module. For these types, the comparison also type-checks
a nonisolated Swift 6 client that passes each type to a generic function
requiring the protocol. On macOS the client targets the module's minimum OS
version and guards each check for the availability of the type and protocol.
A conformance that works only on the release side needs review.
Keep explicit client tests for other platforms and for conformances that
already require a newer OS or a particular actor.

Swift can omit an availability restriction from its symbol graph. For example,
adding `@available(*, noasync)` stops an async caller from using a synchronous
method in Swift 6. The API digester records the attribute without naming the
restriction. If the number of unreported availability attributes increases,
the comparison asks for review. Check the source to identify the restriction.
Replacing one omitted attribute with another can leave the count unchanged.

The symbol graph omits `@_disfavoredOverload`. The comparison reads this
attribute from the API digester by matching Swift declaration identifiers.
Moving it between existing overloads can change which function a client saves
with `let make = Search.dijkstra`, even when the argument labels and return
types of both declarations stay the same.

## Review a change

1. Reproduce the old spelling with a call in the external client. Run it against both packages. Preserve the client test when fixing an accidental break. The register cannot override a failed client.
2. Check each affected declaration and overload. For an intentional incompatibility, document the old expression, its replacement and any behavior change in the [migration guide](../../Sources/Graphs/Graphs.docc/Migration.md).
3. Add a narrowly scoped group to `<published-tag>.json` in this directory. Include a reason, migration instructions, the exercised client function and the applicable traits. Copy the exact `[owner, old declaration, new declaration]` entries and digester messages from the report. Include the replacement declaration when a factory moves. An empty old or new string means an addition or removal respectively.
4. List a renamed type once under `renames`, as `"Old": "New"`. The comparison reads the release with the new names, so only other changes to the type still need entries. Write `"Old.Member": "New.Member"` for a nested type that moves or gets another name. Entries in `edits` use the new names on both sides. A name that the release does not declare is an error. Each part of a name must be nonempty. Reviews that cover the same trait must agree on the new name for a type.
5. Run the comparison again and run `python3 -B -m unittest discover -s .github/api-diff`. A group activates on a matching removal, modification or diagnostic. An active group must match in full. A partially moved family, an extra overload removal or a new diagnostic fails the check. Reviews only apply to the named release.

The [cost readers](Client/Sources/Client/CostReaders.swift) client compares the
0.13.0 shortcuts with `.nonnegative` around the corresponding reader. It checks
a nested key path, an edge closure, both property overloads and a saved function
that builds a checked cost. The property is edited after creating the readers.

The `graphInputs()` client inserts parallel edges into an `InlineGraph`,
checks membership and removes them by value. The 0.13.0 review allows
the equality constraint to be lifted from insertion alone.

The `hopMaps()` client reads dictionary overrides through a generic property map
on both releases. It compares a missing key, a stored nil and a replacement
distance with the same overrides passed as a map. It also checks a multi-source
search that ignores the return value and reads only the settled distances after
two expansions. A closure accepts new sources on each call and preserves the original
`Void` writer signature. The release adapter forwards the scoped operations
to 0.14’s graph methods. The candidate binds the sources before choosing the
operation and reports completion from its in-place distance writer. The client also checks that a point query updates the caller’s map and that the empty template remains unchanged.
`observedRoutes()` checks strategy inference and saved paths.
`boundRoutes()` checks reachability with and without a traversal policy.

The `visitProperties()` client saves a DFS depth and marks a traversed
edge in separate sparse maps. Both 0.13.0 and the candidate accept the
explicit property containers and preserve defaults on other descriptors.

The `partitionClusters()` client checks membership in a partial partition.
On macOS with Swift 6.2 or newer it also builds a diagram against 0.13.0 and
the candidate. It passes both the partition and a property map to
`graphClusters(by:)`, ignoring the closure argument so the compiler must
choose the overload from the grouping alone.

The [0.14.0 register](0.14.0.json) covers the change from an enum to a struct for
`GraphArrowhead`. On macOS with Swift 6.2 or newer, [Diagram arrowheads](Client/Sources/Client/DiagramArrowheads.swift)
checks that the six original presets are hashable, appear in `allCases`, and work
with `graphArrowhead` and a switch that handles additional shapes.

The [0.13.0 register](0.13.0.json) covers the four `addEdges(providing:edges:)`
overloads that moved to `MutableVertexPropertyGraph`. The `labeledEdges()`
client still uses the original calls in Core, default and Full. The register
also covers the move of `edges(from:to:)` to `IncidenceGraph`. The
`composedViews()` client checks the original generic call and the order of
parallel edges on an ordered, memoized view. It also checks the neighbor order
and associated sequence type of the seven views that now derive adjacency
without requiring it on the base graph. The `graphCapabilities()` client
keeps the original `EdgeValuedGraph` constraint and `where` clause. It reads
the same edge value on a graph and its reverse after the vertex and edge
descriptors become primary associated types. It also constructs an adjacency
list and an adjacency matrix through the original `RandomGraphConstructible`
constraint and inserts an edge in each. The Full client `randomModels()`
uses all four model factories to create new graphs. It also checks that
the preferential attachment factory can still be saved as a function.

The [0.11.0 register](0.11.0.json) records relaxed graph constraints, derived property conformances, the read-only DFS getter and inherited goal factories. Each active review still requires every removal, replacement and diagnostic in its group.

The [0.12.0 register](0.12.0.json) covers the priority changes to the explicit
Dial and 0–1 BFS factories for all pairs. Both keep their original argument
lists when saved alongside the new stored-value overloads. The review requires
`factoryReferences()` in both default and Full comparisons. The register also
covers the primary associated type of `EdgeStorage` and the new spelling of
`AdjacencyList`, and the renames of `cacheInOutEdges()` to `indexed()` and of
`CacheInOutEdges` to `IndexedEdgeStorage`. These require `adjacencyStorage()` in all
three configurations.
`Path` is called `GraphPath`. Code that reads the route of a query needs no change.
`searchRoutes()` writes the type down.
The groups for `strategyNames()` list every strategy, sequence, result and event
owner with a new name, and the initializers that now say `weight:` like the factories.
The 0.13 hop-count storage changes require `hopMaps()`,
which now passes independent maps by reference and saves the in-place functions.
The result of `addEdges(providing:edges:)` is reviewed with `labeledEdges()`,
which calls every form as a statement.
`graphInputs()` builds inline and weighted graphs from array literals and saves
references to their initializers as the inputs broaden to sequences.
It also restores a bipartite matching through the original array-typed initializer
reference and checks populated and empty array literals on both releases.
Only a graph creates its vertex and edge sequences, and only an algorithm its events.
`graphSequences()` reads them through the graph, as clients of both releases can.
The wider `Codable` conformance of `KeyedGraph` is reviewed with `savedGraphs()`,
which encodes graphs directly and inside a codable owner.
Every graph protocol now names its vertex and edge types as primary associated
types, as `VertexStorage` does with its vertex type. `graphCapabilities()` keeps the
`where` clauses that both releases accept.
Several algorithms had a second public type that ran them on one graph.
`strategyEvents()` checks custom weak and strong component strategies on a
one-way road in every configuration. With Connectivity it also observes DFS,
union-find, Tarjan and Kosaraju through `connectedComponents(using:)` and `stronglyConnectedComponents(using:)`.
`strategyEvents()` observes the strategies that replace both through the event names
that the two releases share. `Engine(on: graph)` calls have no equivalent and move to
a graph query.

Event enums are now nonexhaustive. `openEvents()` lists every current case of one
event and ends with `@unknown default`, which compiles with both releases.
It also observes the pairs that VF2 tries, because the edge event that VF2 never
sent is gone.

A visit without a predecessor and a palette without a color now answer `nil`
instead of stopping the program. `searchRoutes()` and `vertexQueries()` read both
through optionals. The renames of `contains(_:)` on indexed trees and of the numbers that describe a graph family are listed in
[ReleasedNames.swift](Client/Sources/Client/ReleasedNames.swift).

`adjacentVertices(of:)` now follows the direction of the edges on lists, matrices
and keyed graphs. `neighborDirection()` reads the same answers from both releases
by naming the direction it needs.

Vertices and edges no longer come in Swift Collections types. `storedCollections()`
reads them through collection operations that both releases provide.

This is a source check. It cannot cover every downstream extension or guarantee binary compatibility.
