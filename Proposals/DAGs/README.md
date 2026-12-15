# One topological pass, several graph problems

**Proposal.** Start with two questions. How many routes are there from
one source to every vertex? What is the greatest cost of reaching each
vertex, even when some edges have negative cost? Use one operation on
`TopologicallyOrderedGraph` to express both. The same operation also handles
shortest distances and sets of reachable vertices.

[Run the example](Sources/Explore/main.swift) from the repository root with
Swift 6.2 or newer. [DAG.swift](Sources/Explore/DAG.swift) implements the
proposed operations in an executable that imports the local Graphs product.

```sh
swift run --package-path Proposals/DAGs -Xswiftc -warnings-as-errors Explore
```

## Which vertices lie on every longest path?

Start with a weighted network. Two expensive routes merge at C. There
are also two shortcuts. We want every tied optimum without enumerating
the paths, which can be exponential in the number of vertices.

```swift
let network = WeightedGraph<String, Int> {
    ("S", "A", 2)
    ("S", "B", 1)
    ("A", "C", 3)
    ("B", "C", 4)
    ("A", "T", 1)
    ("C", "T", -1)
    ("S", "T", 2)
}
let dag = network.acyclicView()!
let prefix = dag.longestDistances(from: "S", weight: .value)
let suffix = dag.reversed().longestDistances(from: "T", weight: .value)
let optimum = prefix["T"]! // 4
```

| Vertex | Best cost from S | Best cost to T | Sum |
| --- | ---: | ---: | ---: |
| S | 0 | 4 | 4 |
| A | 2 | 2 | 4 |
| B | 1 | 3 | 4 |
| C | 5 | −1 | 4 |
| T | 4 | 0 | 4 |

Every vertex belongs to some optimum. Keeping those vertices would also
keep both shortcuts. Instead, test each edge u → v. Its best possible
route has cost `prefix[u] + weight(u, v) + suffix[v]`. Concatenation is
safe because returning to a vertex in the prefix would create a cycle.

```swift
let critical = dag.filterEdges { e in
    guard let a = prefix[e.source], let b = suffix[e.destination] else {
        return false
    }
    return a + network[e] + b == optimum
}
let entering = critical.pathCounts(from: "S")
let leaving = critical.reversed().pathCounts(from: "T")
let tied = entering["T"]! // 2
let required = critical.topologicalOrder.filter { v in
    entering[v]! * leaving[v]! == tied
}
```

```text
       A
     ↗   ↘
    S     C ──► T
     ↘   ↗
       B
```

Every retained edge advances the best prefix by exactly its cost. Summing
these differences along any retained S–T path gives the optimum. Each
prefix through v can pair with each suffix from v in exactly one way.
A and B each account for one optimum. **S, C and T occur on both.**

For general inputs, first check that T is reachable. The example uses
exact integers and a fixed reachable target. Floating-point equality and
a product of very large counts require separate policies.

## Which graphs can supply a pass?

The `DirectedAcyclicGraph` guarantee alone permits an unbounded tree.
A pass that initializes every vertex needs a finite enumeration and a
complete order. `TopologicallyOrderedGraph` supplies both. A checked
`DAGView` is one way to provide the order. A graph family can often
supply it directly.

```swift
let star = StarGraph(n: 3)
let counts = star.pathCounts(from: star.root)
```

All four counts equal one, including the empty path at the root. The
star lists its leaves before the root. Its topological order puts the
root first, so each leaf receives a contribution before its turn.
The implementation calls the same operation as the weighted network.

## The common operation

Start with one label per vertex. Process a vertex only after all of its
predecessors. Extend its final label along each outgoing edge and combine
the contribution into the destination's label.

```swift
let counts = dag.propagated(
    initial: { $0 == "S" ? 1 : 0 },
    along: { value, _ in value },
    combining: +
)
let reachable = dag.reversed().propagated(
    initial: { Set([$0]) },
    along: { vertices, _ in vertices },
    combining: { $0.union($1) }
)
```

The second computation includes the vertex itself. A shared descendant
appears once in a set. With addition each distinct route contributes.

| Question | Initial label | Along an edge | Combine |
| --- | --- | --- | --- |
| Count paths | One at the source, zero elsewhere | Copy | Add |
| Shortest signed distance | Zero at the source, absent elsewhere | Add cost if present | Smaller present value |
| Longest signed distance | Same | Same | Larger present value |
| Distinct descendants including self | Singleton at each vertex | Copy in reverse | Union |

There is one empty path from the source to itself. Parallel edges contribute
separately. Counts include zero for unreachable vertices. Distances omit
them. Representing absence explicitly preserves negative optima, including
the route C → T of cost −1. Supply a listed source and stable graph.

## When to use a different operation

- **One source and one target.** Existing `pathCount(from:to:)` can ignore
  a cycle outside the route region. A checked DAG requires the entire graph
  to be acyclic. The checks include a cycle on an irrelevant branch.
- **A simpler dependency diagram.** Transitive reduction preserves
  reachability. Here it removes two of four routes. It can change optimum
  costs too. Only reduce when the question tolerates that loss.
- **One concrete path.** A predecessor map can reconstruct a witness. The
  filtered graph above keeps all ties available for subsequent algorithms.
- **No incoming incidences.** The backward examples require a reversible
  graph. A future implementation could traverse the order backward and
  gather successor labels from outgoing rows instead of constructing a
  reverse index. The forward operation uses the order and outgoing rows.

## Cost and design choices

Each pass visits V vertices and E incidences, assuming an unfiltered base
with constant-time descriptor access. Dictionary operations take expected
constant time. Scalar labels need O(V) space. A filtered view may inspect
hidden base incidences. Sets can grow to quadratic total size and union
costs depend on their contents. The checked order survives both filtering
and reversal. An observer in the example records one sort.

I would start with path counts and longest distances. Reuse the library's
`CostDefinition` and investigate a topological strategy for the existing
shortest-distance API before adding another overload. Keep `propagated`
internal until more callers need arbitrary labels. Its result can depend
on ordering when the combining function is order-sensitive. Associative
and commutative combinations avoid that ambiguity for pure operations.

The prototype uses small signed `Int` values and dictionaries. Arithmetic
can overflow even on a compact DAG. A library implementation needs an
explicit overflow policy, cancellation behavior and a way to use caller
property maps. Counts modulo a number are useful for large problems, but
equality of residues cannot certify that a vertex is mandatory.

## Independent checks

[Checks.swift](Sources/Explore/Checks.swift) enumerates all 4,096 loop-free
directed graphs on four labeled vertices. It detects repeated vertices by
walking the input arcs independently. Exactly 543 graphs are acyclic. For
each one, direct enumeration checks every source and destination against
counts, minima, maxima and reverse counts. Deleting vertex zero must remove
exactly `count(s, 0) × count(0, t)` routes for surviving endpoints. Extra
cases exercise isolates, empty graphs, signed costs, parallel edges and
cycles outside the requested route.
