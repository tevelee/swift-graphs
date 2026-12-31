# Directed acyclic graphs and trees

Check a dependency graph once, then reuse its order for different questions.

Suppose Core must build before UI and both must build before App. How many
steps does the longest dependency chain take? How does the answer change
when a target omits UI? Which module has the longest chain of dependents?

```text
Core ───► UI ───► App
  └────────────────▲
```

An edge points from a prerequisite to its dependent. Process vertices in
topological order and give each successor the largest depth seen so far plus
one. By the time a vertex gets its turn, every predecessor has contributed.
A source, including an isolated vertex, starts at depth zero.

@Snippet(path: "Graphs/Snippets/DependencyDepth")

Run `swift run DependencyDepth` with the default traits. Each pass over
the example takes linear time in the number of vertices and edges, assuming
constant-time dictionary operations. The dictionary holds one depth per vertex.

Use <doc:TopologicalPropagation> to count routes, work with signed edge
costs or find the vertices that every longest path passes through.

## Choose where the order comes from

| Starting point | Use | What you get |
| --- | --- | --- |
| A graph that may contain a cycle | `topologicalSort(using: .kahn())` | A result you can inspect for a cycle or use for generations |
| A graph you intend to query repeatedly | `acyclicView()` | An optional `DAGView` with a checked order |
| An existing sort strategy | `acyclicView(using:)` | The same validation for an order produced by your strategy |
| A saved ``TopologicalSortResult`` | `order.acyclicView(in: graph)` | A checked view that reuses the order without sorting again |
| A graph known to have no directed cycles | `DirectedAcyclicGraph` | Acyclicity with outgoing edges |
| A finite graph with a reusable order | `TopologicallyOrderedGraph` | All vertices and a complete order you can traverse in either direction |
| A hierarchy with one path from its root to each vertex | `RootedTree` | The root and its descendant relationships |
| A hierarchy with direct upward navigation | `RootedForest & BidirectionalGraph` | Incoming edges and `parent(of:)` |

The protocols, the strategy-taking overload and the saved order work in Core.
The convenience overload uses Kahn's algorithm from Connectivity. A failed
validation returns `nil`. A cycle, cancellation and an incomplete or invalid
custom order can all cause failure.

A valid order lists every vertex once. Each edge must go from a smaller
position to a strictly larger one. This rejects self-loops and permits
parallel edges. The empty graph has an empty order. Checking the order
takes O(V + E) time and O(V) auxiliary storage in addition to the sort.
The view keeps the graph and the order, preserving descriptors, vertex
enumeration and edge payloads.

Removing the direct dependency from Core to App leaves the build plan
valid. If App must now build before UI, the plan fails the check even
though the revised graph is still acyclic.

```swift
import Graphs

let plan = TopologicalSortResult(sortedVertices: ["Core", "UI", "App"])
let dependencies = InlineGraph(edges: [("UI", "App"), ("Core", "UI")])
let ordered = plan.acyclicView(in: dependencies)
precondition(ordered?.topologicalOrder == plan.sortedVertices)

let revised = InlineGraph(edges: [("Core", "App"), ("App", "UI")])
precondition(plan.acyclicView(in: revised) == nil)
```

Sorting, validation and later queries each read the graph. If a provider
can enumerate its vertices or outgoing edges only once, capture a directed
snapshot first. With hashable vertex and edge descriptors, use
`graph.snapshot().acyclicView()`. The snapshot keeps parallel edges and
isolated vertices. Read edge payloads from the original graph using the
retained descriptors.

## Reuse the order for distance queries

A point query with `.dag()` only needs to rule out cycles on routes between
its endpoints. A whole distance row needs a topological order for the graph.
Use `acyclicView()` once and run the queries on the returned view.

```swift
import Graphs

let routes = WeightedGraph<String, Int> {
    ("A", "B", 3)
    ("B", "C", -5)
    ("A", "C", 4)
}
if let ordered = routes.acyclicView() {
    let rows = ordered.allPairs.distanceRows(using: .dag())
    let fromA = rows.first { $0.source == "A" }
    precondition(fromA?["C"] == -2)

    let reach = ordered.distanceMetrics.eccentricities(using: .dag())
    precondition(reach.radius == .finite(3))
    precondition(reach.diameter == .infinite)
}
```

Going through B reduces the cost from A to C to −2. A can reach every
vertex and its greatest distance is 3, to B. C cannot reach A, so the
diameter is infinite. The queries share the order and compute their own
distances. The rows use Connectivity. The metrics also require Analysis.

To see which edges contribute to each search, pass
`.dag().observing(.edgeExamined) { edge in print(edge) }` to
`distanceRows(using:)`. The observer runs as you request rows.
An edge can be examined again for a different source.

## Use vertex numbers as the order

In a ``LadderGraph``, ``HypercubeGraph`` or ``CompleteBipartiteGraph``, every
edge leads to a larger vertex number. Each graph supplies its vertex range
as `topologicalOrder` in constant time and space, including isolated vertices.
You can pass the graph directly to a function that takes a
``TopologicallyOrderedGraph``.

A route across a ladder can change rails at any one rung. Count the
routes from the start of the top rail to the end of the bottom rail
with the GraphFamilies and Connectivity traits enabled.

```swift
let ladder = LadderGraph(rungCount: 5)
let routes = ladder.pathCounts(from: 0)
print(routes?[9] ?? 0)  // 5
```

## Combine two ordered tasks

Suppose two tasks each have one step left. A Cartesian product lets one
task advance at a time. A strong product also lets both advance together.
The DerivedGraphs and Connectivity traits let you count the schedules
directly from the two task orders.

```swift
import Graphs

let stage = InlineGraph(edges: [(1, 0)])
if let task = stage.acyclicView() {
    let start = Pair(1, 1)
    let done = Pair(0, 0)
    let serial = CartesianProductGraph(left: task, right: task)
    let concurrent = StrongProductGraph(left: task, right: task)
    print(serial.pathCounts(from: start)?[done] ?? 0)      // 2
    print(concurrent.pathCounts(from: start)?[done] ?? 0)  // 3
}
```

All four products pair the supplied orders lazily. For each vertex in the
left order, visit every vertex in the right order. A move either advances
the left coordinate or leaves it fixed and advances the right one. This
also works for the lexicographic product, where advancing the left
coordinate can take you back to the start of the right order.

Reading the order requires no product edges or array of pairs. Traversals
can revisit a factor's outgoing edges, so use repeatable rows.

If both factors guarantee acyclicity without supplying orders, the product
still conforms to ``DirectedAcyclicGraph``. Expanding a DAG with
`expanded(initialState:transition:)` also preserves acyclicity. Each step
follows an edge of the base graph, even when the possible states cannot be
listed.

## Navigate a tree from its root

Every ``RootedTree`` is a ``DirectedAcyclicGraph``. Follow `children(of:)` from the
root to explore a branch. Each child has a unique parent, so two branches
cannot meet again. The hierarchy can grow indefinitely. A traversal of
an unbounded tree needs a stopping condition.

A root, an order and incoming edges are independent capabilities.
``StarGraph`` has all three. ``PathGraph`` always supplies an order, but
can be empty. A tree with only outgoing edges can still supply its root
and identify leaves with `isLeaf(_:)`.

## Reuse the order when the graph changes shape

Filtering preserves acyclicity even when no order is available. If a
graph also conforms to ``TopologicallyOrderedGraph``, its views can
reuse the order.

- Removing edges leaves each remaining edge pointing forward.
- Removing vertices also removes incident edges. Skipping those vertices
  in the original order gives an order of the surviving graph.
- Reversing every edge and reading the order backward preserves the rule.
  The reversed view requires a base with incoming edges.

These operations reuse the order without reading any edges to establish it.
A lazy vertex filter still checks the original vertices as you traverse the
collection. Computing depths reads the surviving incidences, which can
involve scanning hidden edges in the base.

An order stays valid across these transformations, but a depth can change.
In the example, App moves up a level when UI disappears. Compute a fresh
answer on the view. If the underlying graph uses shared mutable storage or a
predicate captures mutable state, keep both stable. Rebuild a checked view
after changing topology or membership.

## Supply an order from the structure itself

With GraphFamilies enabled, a `PathGraph` provides `0 ..< vertexCount` directly.
A `StarGraph` numbers its leaves first and its hub last. Its reversed range
puts the hub first and all its children afterward.

```swift
let star = StarGraph(leafCount: 3)
print(Array(star.vertices()))         // [0, 1, 2, 3]
print(Array(star.topologicalOrder))   // [3, 2, 1, 0]
print(star.root)                      // 3
print(Array(star.children(of: star.root))) // [0, 1, 2]
print(star.isLeaf(1))                 // true
print(star.parent(of: 1) == star.root) // true
```

A rooted tree is nonempty. Every edge points from parent to child and
every non-root vertex has one parent. This guarantees a unique directed
path from the root to each vertex. A single hub with zero leaves qualifies.
A path can be empty, so `PathGraph` supplies only the DAG guarantee.

## Compute heights on an ordered tree

To find the height of a hierarchy, read the topological order backward.
Every child's height is then available when its parent is visited. A leaf
has no children and keeps the initial height of zero. To list just the
leaves, use `tree.vertices().filter { tree.isLeaf($0) }`.

A root is a leaf only if it has no children. `isLeaf(vertex:)`, which every
bidirectional graph has, gives the same answer on a rooted tree. A graph without a
root cannot tell a parent from a child, so there it checks for exactly one edge.

```swift
func height<T: RootedTree & TopologicallyOrderedGraph>(of tree: T) -> Int where T.VertexDescriptor: Hashable {
    var heights: [T.VertexDescriptor: Int] = [:]
    for v in tree.topologicalOrder.reversed() {
        heights[v] = tree.children(of: v).reduce(0) { height, child in
            max(height, heights[child]! + 1)
        }
    }
    return heights[tree.root]!
}
```

This algorithm needs a reusable order and only outgoing edges.
Reversing the graph itself requires incoming edges. The same distinction
applies to upward navigation. A generic function that calls `parent(of:)`
requires `T: RootedForest & BidirectionalGraph`. It reads the first incoming edge,
which is absent at the root. A forward-only tree can record parents during
a downward traversal when a particular query needs them.

Removing the hub from this star leaves three isolated vertices. Reversing
the original star gives the hub three incoming edges. Both views are DAGs.
Neither satisfies the parent rule for a tree. Generic algorithms that only
need an order can still operate on either view.
