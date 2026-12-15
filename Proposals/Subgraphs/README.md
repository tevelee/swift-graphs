# Subgraphs you can keep computing on

**Proposal.** Turn a selection of descriptors into a graph. Start with
`induced(by:)` for vertices. Keep the two meanings of edge selection
explicit. Use the same membership test to inspect the cut around a selection.

[Run the examples](Sources/Explore/main.swift) with Swift 6.2 or newer from
the repository root. This package imports the local Graphs product. Proposed
APIs live only in [Subgraphs.swift](Sources/Explore/Subgraphs.swift).

```sh
swift run --package-path Proposals/Subgraphs -Xswiftc -warnings-as-errors Explore
```

## Which graph does a path describe?

Take a triangle with edge costs 1, 1 and 9, plus an isolated vertex X.
A shortest path from C to A visits C, B, A. The same result supports three
different questions.

```text
     B
  1 / \ 1
   A───C    X
     9
```

```swift
let base = WeightedGraph<String, UInt>(vertices: ["X"]) {
    ("A", "B", 1)
    ("B", "C", 1)
    ("A", "C", 9)
}
let graph = base.undirected()
let path = graph.shortestPath(from: "C", to: "A", weight: .value)!
let region = graph.induced(by: path.vertices)
let route = graph.induced(byEdges: path.edges)
let spanning = graph.retainingEdges(path.edges)
```

| Question | Vertices | Edges | A useful next operation |
| --- | --- | --- | --- |
| What other links exist between the stops? | C, B, A | All three, including the chord | `region.isTree()` is false |
| What did the route use? | C, B, A | CB, BA | `route.isTree()` is true |
| Who becomes disconnected if we keep only these links? | A, B, C, X | CB, BA | `spanning.connectedComponents().componentCount` is 2 |

This difference also matters at length zero. Selecting a path's one vertex
retains that vertex and any self-loops. Selecting its empty edge list gives
an empty edge-induced graph. Retaining those edges leaves all vertices isolated.

## Give an infinite graph a finite boundary

Suppose an integer can advance by one or two steps. The rule has no last
vertex. Supply just the descriptors that belong to the problem.

```swift
let integers = LazyIncidenceGraph { (n: Int) in [n + 1, n + 2] }
let window = integers.induced(by: 0 ... 5)
let ways = window.pathCount(from: 0, to: 5)       // 8
let cut = window.edgesLeaving()                   // 4→6, 5→6, 5→7
let outside = Set(cut.compactMap(integers.destination)) // {6, 7}
```

The eight routes satisfy the Fibonacci recurrence. The cut has three edges
but only two distinct destinations. Resolve these descriptors on the base.
Scanning the restricted rows would hide exactly the edges we want to find.
For an undirected graph each crossing edge has one incidence on the inside.
For a directed graph the operation returns only edges pointing out. Apply the
same selection to the reversed base to inspect incoming crossings.

`withVertices` supplies an enumeration for a lazy graph. A predicate filter
can restrict incidence but cannot invent an enumeration. Here the selection
does both jobs. Enumerating this window calls the row generator zero times.
Exploration still requires each selected row to terminate.

## What survives composition?

```swift
let ordered = window.acyclicView()!.induced(by: [5, 2, 0, 1])
print(ordered.vertices())                // [5, 2, 0, 1]
print(Array(ordered.topologicalOrder))    // [0, 1, 2, 5]
```

The first occurrence of each descriptor determines enumeration order.
Two conditional conformances preserve the capabilities the base supplies.
For a `TopologicallyOrderedGraph`, skipping absent vertices keeps every
surviving edge pointing forward. A `DirectedAcyclicGraph` can also be
implicit. In that case the selection adds enumeration and preserves
acyclicity, but the caller's selection order can point backward.

```swift
let binary = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let forest = binary.induced(by: [6, 2, 3, 4, 5])
let checked = forest.acyclicView()!
```

Removing the root leaves two components, rooted at 2 and 3. The caller
listed 6 before its parent 3. The checked order puts 3 first among the
two. The finite forest can feed a whole-graph computation without ever
enumerating the rest of the original tree.

- **Vertices.** Supply valid descriptors from the immediate base, including
  when nesting selections. The prototype trusts this precondition because
  an incidence graph may have no membership test. For untrusted values on a
  finite graph, intersect the selection with `Set(graph.vertices())` first.
- **Edges.** The two edge operations use `edgeIdentity(of:)`. A reverse
  incidence selects the same underlying edge. A repeated input selects it
  once. A parallel edge with a different identity stays separate. A loop
  still contributes two to undirected degree.
- **Scope.** The prototype requires both incidences for edge selection.
  Directed endpoint pairs alone cannot distinguish parallel edges. Keep
  `filterEdges` for directed predicates until there is an appropriate
  identity guarantee. Vertex induction works in either direction.
- **Ownership.** The view stores the base and reuses its descriptors and
  payloads. Keep topology and predicates stable. The selection is captured
  once, including when the argument is a single-pass sequence.

## Cost model and review decisions

For k supplied vertices, construction takes expected O(k) time and space
using hashing. Enumerating the result takes O(number of unique selections).
Outgoing and incoming queries scan the corresponding base row. A cut scans
the outgoing rows of selected vertices and stores the crossings. Enumerating
all edges can scan the entire base edge list. Restricting a DAG order can
likewise scan the base order. A small selection does not imply a small scan.

The edge-induced operation composes identity filtering with vertex induction
over endpoints. It captures O(number of supplied edges) inputs. A dedicated
adjacency index would speed up repeated queries at the cost of duplicating
storage. Keep that decision with the caller until benchmarks justify it.

I would ship vertex induction first, retaining the existing filtering
implementation. Review whether `edgesLeaving()` should return a lazy
sequence before exposing it. Keep edge selection separate until identity
requirements can be expressed without a runtime precondition. A distance
ball then needs only a bounded traversal followed by vertex induction.
Taking a different selection yields a sphere, with exactly the same API.

## How to challenge the proposal

[Checks.swift](Sources/Explore/Checks.swift) enumerates all 1,024 simple
undirected graphs on five vertices and all 32 vertex subsets. For each of
the 32,768 selections it derives internal edges, opposite endpoints and cut
edges directly from the original pairs. It also checks both edge operations
on each graph. Separate examples exercise reversed incidences, loops,
parallel edges, duplicate input, isolates and empty selections. Change
the edge selection to compare endpoint pairs and the parallel-edge example
will expose the loss of identity.
