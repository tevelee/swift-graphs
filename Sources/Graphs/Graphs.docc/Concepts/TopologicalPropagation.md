# Count routes and find all critical paths

Reuse a topological order for signed distances, path counts and dependencies that occur on every longest route.

## Choose a question

A route through a dependency network can split and rejoin many times.
There can be exponentially many routes even when the network is small.
Often you want a count, an extreme cost or a set of indispensable steps.
A topological pass can answer these questions without creating a path per route.

Use an ordered graph directly, or call `acyclicView()` once on a finite
directed graph. The view validates and retains a complete order. Use
`topologicalSort()` when you need a cycle witness. The same order supports
multiple questions while the topology stays stable. Learn how the views
compose in <doc:DirectedAcyclicGraphs>.

| Question | Operation on an ordered graph | Result |
| --- | --- | --- |
| How many routes reach each vertex? | `pathCounts(from:)` | A count per vertex, including zero for an unreachable one |
| How little or how much can a route cost? | `checkedShortestDistances(from:weight:)` or `checkedLongestDistances(from:weight:)` | A signed cost for each reachable vertex |
| Which steps belong to at least one longest route? | `longestPathSubgraph(from:to:weight:)` | A graph containing all the ties |
| What if my label is a set, a date or a vector? | `propagated(initial:along:combining:)` | A label per vertex, including isolates |
| How do I use my own storage? | `propagate(storingIn:along:combining:)` | In-place updates and a completion flag |

The two propagation operations are available in Core. The named path
operations and `.dag(weight:)` use Connectivity, enabled by default.
Dictionaries require hashable vertex descriptors. Saving a subgraph also
requires hashable edge descriptors. The in-place propagation operation
can use nonhashable vertices with a suitable property map.

## Find the steps shared by every longest path

Suppose an edge adds a change to the running cost of a route. A discount
can be negative. There are four ways to get from S to T in this network.

| Route | Total |
| --- | ---: |
| S → T | 2 |
| S → A → T | 3 |
| S → A → C → T | 2 + 3 − 1 = 4 |
| S → B → C → T | 1 + 4 − 1 = 4 |

Both longest routes pass through C. Keeping every vertex on a longest
route would also keep the two shortcuts. Instead, keep just the edges that
achieve the best cost and lead to T. Run `swift run CriticalPaths` to
compute this subgraph and inspect every tie.

@Snippet(path: "Graphs/Snippets/CriticalPaths")

The example computes entire rows from S. The source has distance zero and
one empty path to itself. Two parallel edges count separately. A destination
that can only be reached at negative cost keeps that negative distance.
Unreachable vertices have no entry in a distance dictionary.

The critical subgraph records every incoming edge that attains the best
prefix at its destination. A better prefix displaces earlier candidates.
An iterative walk back from T through these saved edges keeps only the
vertices and edges on optimal routes to T. The walk uses the saved
predecessors, so even a graph with only outgoing edges can build this view.
The view preserves the original descriptors, edge properties and relative
order. It contains a single vertex for a route from S to itself, and the
operation returns nil when T is unreachable.

```text
       A
     ↗   ↘
    S     C ──► T
     ↘   ↗
       B
```

Counting on the critical subgraph yields two routes. Reversing it gives
the counts of suffixes ending at T. Reversal requires a bidirectional
base. Every prefix to v pairs with every suffix from v because revisiting
any other vertex would create a directed cycle. This gives a useful test.

```text
routes through v = prefixes[v] × suffixes[v]
v is mandatory when routes through v == total
```

The product cannot exceed the total number of routes when both counts
refer to the same endpoints and the same DAG. B lies on one route.
S, C and T lie on both. For a schedule whose edge costs represent durations,
these steps are shared by all critical paths.

## Decide what to propagate

Each predecessor contributes before a vertex takes its turn. A propagation
starts with one seed per vertex. For each outgoing edge, `along` transforms
the source label, then `combining` merges that contribution into the
destination's current label.

The next example asks two different questions about the same build.
Which modules depend on Core, including Core itself? When can App start
if Core is ready at time 5? Run `swift run PropagatedLabels`.

@Snippet(path: "Graphs/Snippets/PropagatedLabels")

The first pass starts each vertex with a set containing itself and sends
the sets toward prerequisites. Union includes App once even though there
are two dependency chains to it. Replacing sets with counts and union
with addition would count both paths.

The second pass starts with a caller-owned property map. A step along an
edge adds its delay. The maximum incoming time determines readiness. In
the example all delays are nonnegative and zero is a lower bound at every
vertex. For a signed source-to-all query use the distance operations so
that unreachable vertices cannot seed spurious routes.

Seed a different map for each run. Each vertex needs a distinct slot.
The operation handles the supplied topological order and then each
vertex's outgoing incidence order. An order-sensitive combining function
can produce different answers under another valid order. If a closure
throws, writes completed before the throw remain in a supplied map.
For a recurrence that reads several arbitrary predecessors directly,
consider `MutablePropertyMap.tabulate` instead.

## Reuse the shortest-distance strategy

To log examined edges or fill an existing distance map, pass the
`.dag(weight:)` strategy to the regular shortest-distance interface.
The map must initially read nil everywhere.

```swift
var distances: [String: Int] = [:]
var examined = 0
let complete = dag.shortestDistances(
    from: "S",
    storingIn: &distances.propertyMap,
    using: .dag(weight: .value).observing(.edgeExamined) { _ in
        examined += 1
    }
)
if complete { print(distances["T"] as Any) }
```

Only reachable vertices generate edge examinations. Use `.map(costs)`
for edge costs from a separate property map. The same strategy also
works with `lazy.shortestDistancesForAllPairs(repeating:)` for on-demand analysis from several
sources. See <doc:PropertiesAndPropertyMaps> and <doc:ObservingAlgorithms>.

## Choose the right scope and precision

- A checked view requires the entire graph to be acyclic. For one
  source and one destination, `pathCount(from:to:)` and the existing
  endpoint path strategies only require an acyclic route region.
  An unrelated cycle can make the distinction important.
- A transitive reduction preserves reachability but can change counts,
  costs and ties. It would remove two of the four S–T routes above.
- For fixed-width counts the default is `Int`. Ask for a different width
  with `pathCounts(from:as:)`. If any count exceeds that width the entire
  row is nil. For custom arithmetic, propagate your own labels.
- Integer distance comparisons retain out-of-range candidates until the
  best value is known. A losing candidate that overflows cannot displace
  a representable optimum. An out-of-range final optimum at any reachable
  vertex makes the checked row nil. The critical subgraph can still select
  exact routes because it does not have to return those numeric totals.
- Floating-point sums must be finite. Comparisons use exact equality of
  accumulated labels. Rounding can affect which prefixes tie. Prefer
  integer units when every tied route matters. Custom additive types must
  support all sums they encounter.
- A missing source or cancellation also makes a checked dictionary nil.
  Generic strategy overloads that return only a map or dictionary cannot
  signal an incomplete row. Use the inout completion flag or the checked
  `weight:` overload when completeness matters. For task cancellation,
  run the pass inside `withTaskCancellation`.

## Costs

With constant-time label operations, the named passes take expected
O(V + E) time and O(V) space. Saving all optimal predecessors can take
O(V + E) space. A filtered graph can still scan hidden base incidences.
Set labels can occupy quadratic space and the time for union depends on
their sizes. In-place propagation uses constant additional storage outside
the supplied map, graph iteration and labels.
