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

## Choose where the order comes from

| Starting point | Use | What you get |
| --- | --- | --- |
| A graph that may contain a cycle | `topologicalSort(using: .kahn())` | A result you can inspect for a cycle or use for generations |
| A graph you intend to query repeatedly | `acyclicView()` | An optional `DAGView` with a checked order |
| An existing sort strategy | `acyclicView(using:)` | The same validation for an order produced by your strategy |
| A graph whose structure gives an order | `DirectedAcyclicGraph` | A reusable collection you can traverse in either direction |
| A hierarchy with one parent per non-root vertex | `Tree` | The root, outgoing edges and an order |
| A hierarchy with direct upward navigation | `Tree & BidirectionalGraph` | Incoming edges and `parent(of:)` |

The protocols and the strategy-taking overload are available in Core. The
convenience overload uses Kahn's algorithm from Connectivity. A failed
validation returns `nil`. A cycle, cancellation and an incomplete or invalid
custom order can all cause failure.

A valid order lists every vertex once. Each edge must go from a smaller
position to a strictly larger one. This rejects self-loops and permits
parallel edges. The empty graph has an empty order. Checking the order
takes O(V + E) time and O(V) auxiliary storage in addition to the sort.
The view keeps the graph and the order, preserving descriptors, vertex
enumeration and edge payloads.

## Reuse the order when the graph changes shape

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

With GraphFamilies enabled, a `PathGraph` provides `0 ..< n` directly.
A `StarGraph` numbers its leaves first and its hub last. Its reversed range
puts the hub first and all its children afterward.

```swift
let star = StarGraph(n: 3)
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

## Walk a tree with outgoing edges alone

To find the height of a hierarchy, read the topological order backward.
Every child's height is then available when its parent is visited. A leaf
has no children and keeps the initial height of zero. To list just the
leaves, use `tree.vertices().filter { tree.isLeaf($0) }`.

On a bidirectional tree, the label distinguishes two questions. For a
non-root vertex, the single parent edge makes both tests equivalent.
At the root, they differ.

| Root | `tree.isLeaf(root)` checks for no children | `tree.isLeaf(vertex: root)` checks for degree one |
| --- | --- | --- |
| No children | true | false |
| One child | false | true |
| Multiple children | false | false |

```swift
func height<T: Tree>(of tree: T) -> Int where T.VertexDescriptor: Hashable {
    var heights = [T.VertexDescriptor: Int]()
    for v in tree.topologicalOrder.reversed() {
        heights[v] = tree.children(of: v).reduce(0) { height, child in
            max(height, heights[child]! + 1)
        }
    }
    return heights[tree.root]!
}
```

Reversing the order works even if the tree generates children on demand.
Reversing the graph itself requires incoming edges. The same distinction
applies to upward navigation. A generic function that calls `parent(of:)`
requires `T: Tree & BidirectionalGraph`. It reads the first incoming edge,
which is absent at the root. A forward-only tree can record parents during
a downward traversal when a particular query needs them.

Removing the hub from this star leaves three isolated vertices. Reversing
the original star gives the hub three incoming edges. Both views are DAGs.
Neither satisfies the parent rule for a tree. Generic algorithms that only
need an order can still operate on either view.
