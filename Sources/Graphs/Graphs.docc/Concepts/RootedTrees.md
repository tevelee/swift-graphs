# Index trees and query their subtrees

Choose a root, inspect a branch and reuse the same traversal to answer questions about an entire hierarchy.

A network engineer needs the cable length below each junction and a good place
to install a service that reaches every junction in few hops. The physical network has no preferred root.
Choose A to define which cables lie below a junction. Compare service
locations directly on the unrooted network.

```text
          A
       3 / \ 5
        B   C
     2 / \4  \1
      D   E   G
          |6
          F
```

The numbers are cable lengths. Run `swift run TreeDistances` to compute both answers.

@Snippet(path: "Graphs/Snippets/TreeDistances")

A and B form the center. From either junction the service reaches every other junction in at most three hops. F and G form the periphery, five hops apart. The same saved eccentricities give both sets.

## Choose a starting point

To select parents during a search, index saved shortest paths or keep
disconnected components, see <doc:ProducingTrees>.

| Starting point | Operation | What it establishes |
| --- | --- | --- |
| A listed graph that may contain cycles or disconnected components | `graph.rooted(at: root)` | Checks the entire graph and returns an optional ``IndexedRootedTree`` |
| A finite ``RootedTree`` | `tree.indexed()` | Keeps its root and indexes all descendants |
| A large or unbounded ``RootedTree`` | `tree.indexed(throughDepth: 3)` | Keeps four levels, including the root at depth zero |
| An existing ``IndexedRootedTree`` | `tree.subtree(rootedAt: child)` | Changes the visible range without another traversal |

Use an undirected view when a connection can be followed either way. Any vertex
of an undirected tree can be the root. A directed graph must already have every
edge pointing away from the requested root. To orient an undirected tree from
a different junction, call `rooted(at:)` on the same undirected base again.

Validation requires a listed root and exactly V − 1 logical edges. Reaching all
V vertices from that root already takes V − 1 discovery edges, leaving no room
for an extra edge, a parallel edge or a loop. The check rejects an empty graph
and accepts a single vertex with no edges.

A vertex list and outgoing rows are enough to build the index. For example,
a depot can list its stops on demand, even when the depot comes last.

```swift
let routes = [[], [2], [], [1, 0]]
let deliveries = LazyIncidenceGraph(neighbors: { routes[$0] }).withVertices(routes.indices)
if let tree = deliveries.rooted(at: 3) {
    print(tree.depth(of: 2) == 2) // true, via stop 1
}
```

If the vertex list or outgoing rows can be read only once, build the index
before running any other queries on the original graph. `rootedForest()`
keeps the children it encounters while finding the roots. On an undirected
graph, `tree()` and `forest()` save the return edges during traversal, so
the index can still answer path queries in either direction.

Use `path(from:to:)` on an indexed tree or forest to follow the saved edges.
In the network above, `hierarchy.path(from: "B", to: "F")` follows B, E, F
when the root is A. The return trip needs an undirected tree. A path between
different components is always `nil`.

These indexes use the preorder range to check reachability and parent positions
to reconstruct the route. A path of k edges takes expected O(k + 1) time and
space. An unreachable destination takes expected O(1) time. A generic
``Forest`` without a known index can still search the entire component.

With the Optimization trait, choose a minimum spanning tree first
when the network contains redundant links.

```swift
let graph = links.undirected()
let spanning = graph.minimumSpanningTree(weight: .value)
let hierarchy = spanning?.rooted(at: "A")
```

A disconnected network gives nil. Use `graph.minimumSpanningForest(weight: .value)`
to keep every component, including isolates. Calling `rootedForest()` on
that result indexes each component separately.

## Follow a branch

On the tree rooted at A, `tree.parent(of: "F")` returns E and
`Array(tree.ancestors(of: "F"))` gives E, B, A. Inside the subtree rooted
at B the same walk stops at B. To visit only B's immediate children, use
`tree.children(of: "B")`. This visits D and E and skips F.

Indexed rooted trees and forests read these relationships from the saved
traversal order. After locating the starting vertex, each step takes constant
time and uses no edge endpoint lookups on the original graph.

## Keep the declared partitions

When the base graph conforms to ``BipartiteGraph``, its indexed trees and spanning
forests keep each vertex on its original side. Rooting a tree at a right vertex
leaves it on the right. Each partition follows the result’s vertex order and
includes isolates. A subtree lists only its own vertices and returns `nil` for
a partition lookup outside the subtree.

With the Optimization trait, `tree.maximumMatching()` uses Hopcroft–Karp and
reports unmatched vertices by side. Use `tree.maximumMatching(using: .blossom())`
for the general matching result.

## Combine each child's contribution

`subtreeValues(initial:combining:)` visits vertices in reverse topological
order. It initializes a value for the vertex and folds in each completed
child value in outgoing edge order. The closure receives the connecting
edge, so it can also read that edge's properties. A leaf retains its initial
value. In the example, the cable below B includes the links BD, BE and EF,
for a total length of 2 + 4 + 6 = 12. It excludes AB.

Count vertices instead by giving each vertex one unit.

```swift
let sizes = tree.subtreeValues(
    initial: { _ in 1 },
    combining: { total, _, size in total += size }
)
```

For a single branch, `tree.subtree(rootedAt: "B")?.vertexCount` reads its size
directly. The fold is useful when every vertex needs a result. The same
bottom-up operation computes `heights()` with a maximum in place of addition.
Height measures the longest downward path in edges. Depth measures the path
from the current root.

## Move the answer to every junction

`distanceSums()` ignores the cable lengths and counts the edges between
each pair of vertices in either direction. Start at A. The sum of depths
is 11. Moving from A to B makes the four vertices under B one hop closer
and the other three one hop farther away. The new sum is 11 − 4 + 3 = 10.

For any parent p and child c with k vertices in the child's subtree, the
same argument gives `sum[c] = sum[p] - k + (vertexCount - k)`. Preorder
puts p first, so one pass computes the remaining totals.

| Vertex | Depth | Subtree size | Height | Total hops |
| --- | ---: | ---: | ---: | ---: |
| A | 0 | 7 | 3 | 11 |
| B | 1 | 4 | 2 | 10 |
| C | 1 | 2 | 1 | 14 |
| D | 2 | 1 | 0 | 15 |
| E | 2 | 2 | 1 | 13 |
| F | 3 | 1 | 0 | 18 |
| G | 2 | 1 | 0 | 19 |

B minimizes the total. The worst-case sum for a tree of V vertices is
V(V − 1)/2. If any sum exceeds the fixed-width count type, the result
is empty for the entire tree or forest. For example, on a chain of 24
vertices each endpoint has a total of 276 hops. This exceeds `UInt8.max`,
so `distanceSums(as: UInt8.self)` returns an empty dictionary.
Use `distanceSums(as: Int64.self)` for large trees on a 32-bit platform.

On a rooted forest or an undirected spanning forest, `distanceSums()` and `rerootedValues` work independently
in each component. Cut the cable to E. Only E and F remain in that branch,
so the total at E drops to one hop. An isolated junction has total zero.

```swift
let forest = tree.filterEdges { tree.destination(of: $0) != "E" }
let sums = forest.distanceSums()
print(sums["E"]!)  // 1
```

## Minimize the longest trip

Suppose a technician must reach every junction within three hops. From B the
most distant junction is G via A and C. From A the longest trip ends at F.
Both A and B qualify. The radius is three hops and the diameter is five,
from F to G. A minimum spanning tree supports these queries directly.
With Optimization enabled, `links.undirected().minimumSpanningTree(weight: .value)?.eccentricities()`
measures the selected links.

Read both from `network.eccentricities()` on the unrooted tree or
`tree.undirectedEccentricities()` on a rooted tree. The calculation
follows links both ways and stays within the current subtree. The general
`eccentricities(using:)` query follows outgoing edges, so a leaf in a
nontrivial directed tree cannot reach its parent.

To measure cable length instead, give each junction an initial distance
of zero, take the maximum across branches, and add each link's length
when crossing it.

```swift
let farthest = network.rerootedValues(initial: { _ in 0 }, combining: max, across: { length, edge in
    length + network[edge]
})
```

B now has a unique advantage. Its farthest trip is 10 to F, compared with
13 from A. Measuring hops only required adding one at each crossing.

The first pass combines each vertex's descendants. On the way back down,
B needs to tell E how far it can travel through B without turning back into E.
Combine the branches before and after E and add the length of BE. Caching
the running results on both sides keeps the work linear even at a junction
with thousands of children.

The combining operation must be associative. Each vertex contributes its
own value first, then the original parent branch, then the original children
in outgoing order. The crossing closure sees the original edge descriptor
in both directions. Use fixed-size values for linear storage.

## Explore a tree without listing it

Every ``RootedTree`` is a ``DirectedAcyclicGraph``. A hierarchy can keep growing
even though there is no way to follow child edges back to the root.
``LazyTree`` represents one with a root and a function that supplies the
children of a vertex. Run `swift run LazyHierarchy` to explore its first
three levels.

@Snippet(path: "Graphs/Snippets/LazyHierarchy")

Breadth-first search stops after discovering seven vertices. Only the
child rows for 1, 2 and 3 are needed. Asking for the children of 5
afterward computes just that row. The provider can be called again, so
make each row stable. Keep every generated value within the range of its
descriptor type. The integer example deliberately bounds the search.

The provider defines the tree. Give each non-root vertex exactly one
parent and exclude the root from all child collections. If two branches
can reach the same descriptor, use ``LazyIncidenceGraph`` instead, or
identify each occurrence by its path when the hierarchy is the subject.
Validating an entire unbounded hierarchy at construction would never finish.

## Keep the index as small as the question

This binary tree can keep generating children. Run `swift run IndexHierarchy`
to inspect only the first 15 vertices.

@Snippet(path: "Graphs/Snippets/IndexHierarchy")

The index never requests children at the depth limit. Vertex 14 is a leaf
of this finite tree while the original provider still gives it children.
A limit of zero reads no child rows. Omitting the limit requires a finite
tree.

Depth-first search records a position when discovering each vertex and
an exclusive end when finishing it. Every descendant falls inside that
half-open interval. Subtree views retain the same tables, including the
original descriptors. Their vertex and edge slices can start at nonzero
indices. Keeping a small branch alive also keeps the entire index alive.
The branch root has depth zero, no incoming edge and no parent. Nested
subtrees cannot reach outside that branch.

## Choose a common ancestor query

A single `lowestCommonAncestor(of:and:)` on a rooted tree walks upward
until its current subtree includes the other vertex. A vertex counts as
its own common ancestor. By contrast, `isAncestor(_:of:)` tests strict
ancestry and excludes equality.

For repeated queries on a deep hierarchy, prepare an ``AncestorIndex``
once. Even a tree with only outgoing edges can build one when it also
supplies a topological order. Its first row maps vertices to parents.
Each later row doubles the jump distance by composing the previous row
with itself. A query first lifts the deeper vertex until both depths
match. If the vertices differ, take the largest jumps that still keep
them apart. The next parent is their lowest common ancestor.

An indexed rooted tree or forest already knows each child's position.
Both `ancestorIndex()` and `pathSumIndex(using:)` reuse those positions
without asking the original graph for endpoints. If you also need sums,
build only the path-sum index and use its `ancestors` property.

An index prepared on a subtree stops at its root. Zero steps returns the
starting vertex. An unknown vertex, a negative step count or a jump past
the root returns nil. The distance between two vertices adds their
distances to the common ancestor. A directed path query on the tree
follows only child edges, so a sibling can have a finite separation
even when no directed route exists.

## Measure a route between branches

In the cable network above, the path from D to F runs through B and E.
To find a junction at a given step, use `vertex(at:from:to:)` on the
ancestor index. If you also need the cable length, build a ``PathSumIndex``
and reuse its ancestor tables for both questions.

```swift
let cables = tree.pathSumIndex(using: tree.edgeMap { tree[$0] as Int })
let length = cables.sum(from: "D", to: "F")                     // 12
let second = cables.ancestors.vertex(at: 2, from: "D", to: "F") // E
```

The index reads every edge value once and stores the length from the root
to each vertex. Subtracting the length to B from each endpoint's total
leaves the two branches, D to B and B to F. Each cable has the same length
in both directions. Rebuild if a cable length changes. Both queries return
nil across components, and a step outside the path also returns nil.

## Keep left and right positions

A ``BinaryTree`` combines ``RootedTree`` and ``BinaryIncidenceGraph``. For
example, give each vertex of an infinite heap two children and index its
first three levels before asking for the leftmost vertex.

```swift
let heap = LazyBinaryTree(root: 1) { n in
    (left: 2 * n, right: 2 * n + 1)
}
let levels = heap.indexed(throughDepth: 2)
print(Array(levels.inorder()))             // [4, 2, 5, 1, 6, 3, 7]
print(Array(levels.mirrored().inorder()))  // [7, 3, 6, 1, 5, 2, 4]
```

The `inorder()` sequence needs only a stack of ancestors. An unbounded
left descent never reaches a first vertex. For a graph with shared children
or cycles, use `.dfs(order: .inorder)` from a chosen vertex. DFS tracks
discoveries and skips previously visited children.

A position belongs to an edge independently of sibling iteration order.
A weighted search tree can list its right child first. Cutting its left
edge leaves the other child on the right, and the result is a ``BinaryForest``.
A mirrored view swaps the positions without changing the parent edges.

Use `heap.memoized()` to share a generated pair between position queries and
outgoing traversal. With `heap.mirrored().memoized()`, looking up an edge by
its endpoints also uses that pair. An empty position stays empty until the
entry is evicted or you invalidate the cache.

### Encode and follow a path

A left turn can stand for zero and a right turn for one. Use the existing
path fold to assign a code to every vertex, or ask for a single route.

```swift
let codes = levels.pathValues(initial: "") { prefix, edge in
    prefix + (levels.position(of: edge) == .left ? "0" : "1")
}
print(codes[5]!)                                     // 01
print(levels.positions(to: 5)!)                      // [.left, .right]
print(heap.descendant(at: [.left, .right])!)         // 5
```

Paths start at the current root. Selecting a subtree drops the prefix
above its root. Following a path into a vacant position returns nil.

### Distinguish a missing left operand from a missing right operand

The positional overload of `subtreeValues` supplies both child results at
once. Here the left and right branches have opposite signs. Removing the
left branch keeps the right contribution negative.

```swift
let cut = levels.filterEdges { $0.destination != 2 }
let values = cut.subtreeValues { vertex, left, right -> Int in
    vertex + (left ?? 0) - (right ?? 0)
}
print(values[3]!)  // 3 + 6 - 7 = 2
print(values[1]!)  // 1 + 0 - 2 = -1
```

## Work and storage

| Operation | Time | Additional storage |
| --- | --- | --- |
| Validate and index a listed graph | O(V + E) | O(V) |
| Index k vertices from a known tree | O(k) | O(k) |
| Parent, depth, membership, edge lookup, strict ancestry or subtree view | O(1) | O(1) |
| One lowest common ancestor | O(h + 1) | O(1) |
| All distance sums, heights, undirected eccentricities or a fold for all roots | O(V) | O(V) |
| Prepare binary lifting | O(V log(h + 2)) | O(V log(h + 2)) |
| Jump, distance, common ancestor, path position or path sum with the index | O(log(h + 2)) | O(1) |

Here h is the tree height. Bounds assume expected constant-time hashing,
constant-time callbacks and endpoint lookups, and linear row generation.
Keep shared topology and selection predicates stable while consuming an
index. Rebuild after structural changes. Use `withTaskCancellation` to stop
a large computation and throw away interrupted results.
