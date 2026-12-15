# Root a tree once and reuse its structure

**Proposal.** Start with a checked `rooted(at:)` conversion. Let the result
behave as a `Tree` in ordinary graph algorithms. Give it a preorder so that
a subtree is a slice. Offer an ancestor index as an explicit second step
for workloads with many queries.

[Run the example](Sources/Explore/main.swift) from the repository root with
Swift 6.2 or newer. The proposed operations live in this executable, which
uses the local Graphs product.

```sh
swift run --package-path Proposals/RootedTrees -Xswiftc -warnings-as-errors Explore
```

## From a network to a hierarchy

A network has the six unit-cost links below and an expensive extra link
between E and G. Which junction should host a service to minimize the
sum of hop distances across the minimum spanning tree?

```text
        A
      /   \
     B     C
    / \     \
   D   E     G
       |
       F
```

Rooting the original network fails because it contains a cycle. Make
the decision about which links to keep before asking for a hierarchy.

```swift
let graph = base.undirected()
let mst = graph.minimumSpanningTree(weight: .value)
let chosen = Set(mst.edges.map(graph.edgeIdentity))
let spanning = graph.filterEdges { chosen.contains(graph.edgeIdentity(of: $0)) }
let tree = spanning.rooted(at: "A")!
let totals = tree.distanceSums()
```

Selecting by identity retains both incidences of each chosen edge, even
when traversal uses the opposite direction. Keeping the original vertices
also reveals a disconnected input. A forest cannot pass as a single tree.

| Vertex | Depth from A | Subtree size | Height | Sum of distances |
| --- | ---: | ---: | ---: | ---: |
| A | 0 | 7 | 3 | 11 |
| B | 1 | 4 | 2 | 10 |
| C | 1 | 2 | 1 | 14 |
| D | 2 | 1 | 0 | 15 |
| E | 2 | 2 | 1 | 13 |
| F | 3 | 1 | 0 | 18 |
| G | 2 | 1 | 0 | 19 |

**B wins.** Start with the sum of depths at A. Moving from A to B makes
the four vertices under B one step closer and the other three one step
farther. The new sum is 11 − 4 + 3 = 10. For every parent p and child c
the same argument gives a linear-time pass in preorder.

```text
sum[c] = sum[p] + vertexCount − 2 × subtreeSize[c]
```

In the other direction, visit children before their parent to compute
heights. Every leaf has height zero. Each internal vertex takes the maximum
child height plus one. Neither pass rebuilds the tree for a different root.

## Subtrees retain their meaning as graphs

```swift
let branch = tree.subtree(rootedAt: "B")!
print(Array(branch.vertices()))                       // B, D, E, F
print(Array(branch.children(of: branch.root)))        // D, E
let leaves = branch.vertices().filter { branch.isLeaf($0) }  // D, F
print(branch.parent(of: "B") == nil)                  // true
print(branch.depth(of: "F")!)                         // 2
print(branch.lowestCommonAncestor(of: "D", and: "F")!) // B
```

The children of B are D and E. The leaves under B are D and F because E
has a child of its own. Use `branch.isLeaf(v)` to check for no children.
The graph predicate `branch.isLeaf(vertex: v)` checks for degree one.
They differ when the branch root has zero or one child.

[RootedTree.swift](Sources/Explore/RootedTree.swift) observes the existing
depth-first search. Discovery records the next preorder position. Finishing
records the first position after all descendants. The half-open interval
for B is `1..<5` in the order A, B, D, E, F, C, G. It gives the subtree's
size, membership and enumeration. Strict ancestry additionally excludes
equality. A vertex is its own lowest common ancestor with itself.

The new root hides the incoming parent edge. Depth is relative to that root.
Nested selections cannot escape their parent subtree. The slice shares the
original tables, so keeping a small branch alive also retains the full index.
Preorder is a valid topological order because every edge goes from parent
to child. An arbitrary topological order need not keep subtrees contiguous.
This is why interval queries belong to this representation.

## Turn an implicit tree into a finite index

The root and a child function are enough to define a tree. When the task
needs every vertex, decide how much of the hierarchy to keep. This example
keeps four levels, with the root at depth zero.

```swift
let binary = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let tree = binary.indexed(throughDepth: 3)
let count = tree.vertexCount                  // 15
let parent = tree.parent(of: 14)              // 7
let gap = tree.ancestorIndex().distance(from: 8, to: 15) // 6
let heights = tree.heights()                  // heights[1] == 3
```

The index reuses the same depth-first traversal as checked rooting.
Its input already promises a tree, so it needs neither an edge count nor
a vertex list for validation. The depth limit includes the boundary.
DFS can request a boundary row to reject the edges leaving it. It never
descends into those children. Vertex 8 is a leaf of the index and still
has children 16 and 17 in the original tree.

Index construction takes time proportional to the vertices visited and
the incidences examined, plus the cost of generating those rows. Tables
take linear space in the visited vertices. Repeated parent, height and
ancestor queries on this index do not regenerate child rows. Omit the
depth limit only when the reachable tree is finite. A limit of zero
retains just the root.

## Which operations need incoming edges?

A `Tree` can generate its children on demand. The root and outgoing edges
are enough to follow every branch. A tree with a reusable order can
compute heights even when the graph cannot reverse its edges.

| Capability | Operations |
| --- | --- |
| `Tree` | Read the root, use `children(of:)` and `isLeaf(_:)` |
| `Tree` with hashable vertices | Index a finite tree or a depth-limited part of one |
| `Tree & TopologicallyOrderedGraph` with hashable vertices | Compute heights or build an ancestor index from outgoing edges |
| `Tree & BidirectionalGraph` | Look up a parent directly and reverse the graph |
| `RootedTree` | Also use the stored preorder intervals for subtrees, depths and strict ancestry |

The concrete `RootedTree` stores both a preorder and incoming discovery
edges. It conforms to all three protocols. A direct parent query reads at most one edge.
There is no implicit scan of the tree to find a parent.

For an ordered tree with outgoing edges alone, prepare one index and share it
across the queries. The forward-only binary tree in the checks numbers
vertices in breadth-first order, with children 2i and 2i + 1.

```swift
let tree = BinaryTree()
let index = tree.ancestorIndex()
let parent = index.parent(of: 7)                      // 3
let common = index.lowestCommonAncestor(of: 5, and: 6) // 1
let height = tree.heights()[tree.root]                // 2
```

## Match the query to the workload

```swift
let common = tree.lowestCommonAncestor(of: "F", and: "G") // A
let index = tree.ancestorIndex()
let grandparent = index.ancestor(of: "F", steps: 2)         // B
let separation = index.distance(from: "F", to: "G")         // 5
let route = tree.shortestPath(from: "F", to: "G")           // nil
```

Separation counts edges along the unique undirected path. Subtract twice
the common ancestor's depth from the sum of the two depths. A directed
route must follow child edges. Use `tree.parent(of:)` for a single step up
or `tree.reversed()` for an upward traversal on this bidirectional tree.

| Work | Time | Extra storage |
| --- | --- | --- |
| Check a listed graph and build the tree | O(V + E) | O(V) |
| Depth, parent, strict ancestry or subtree view | O(1) expected | O(1) |
| Enumerate a subtree with k vertices | O(k) | O(1) for the slice |
| One lowest common ancestor by parent steps | O(h + 1) | O(1) |
| Prepare binary lifting | O(V log(h + 2)) | O(V log(h + 2)) |
| Jump or query the prepared index | O(log(h + 2)) | O(1) |
| All distance sums or heights | O(V) | O(V) |

Here h is the height. Bounds assume constant-time base descriptor access,
expected constant-time hashing and linear iteration over the input.
[Ancestors.swift](Sources/Explore/Ancestors.swift) records each child's
parent and depth in a single downward pass. It stores one row for each
useful power of two. Each row composes the previous jump with itself.
To find a common ancestor, first lift the deeper vertex until the two
depths match. If the vertices now coincide, return that vertex. Otherwise,
take the largest jumps that keep the two
vertices distinct. Their next parent is the answer. This works for any
topological order and requires no subtree intervals.

A zero-step jump returns the vertex. Negative steps, an unknown vertex or a jump past
the root return `nil`. An index prepared on a branch stops at that branch's root.

## What should become public?

1. Start with validation, parents, children, depth and subtrees. Require
   a nonempty graph, a listed root, exactly V − 1 logical edges and a
   traversal that reaches every vertex. Reaching V vertices already uses
   V − 1 discovery edges. There is no room for a loop, extra parallel edge
   or cycle. In a directed graph the supplied edges must already point away
   from the root. A singleton with zero edges works.
2. Keep the parent walk for occasional queries. Review the extra memory
   and naming of the binary lifting index separately. Consider a more
   explicit name for undirected separation before publishing it.
3. Keep the two passes as recipes while exploring shared tree operations.
   Weighted distance sums would multiply the change by the crossed edge's
   cost. A generic rerooting operation should also justify its complexity
   on problems where the contribution from a child cannot be subtracted.

The prototype assumes stable topology, a completed traversal and totals
that fit in `Int`. A library implementation should honor cancellation and
decide how to report incomplete validation. The view keeps edge payloads
and currently builds a table of child rows even for an already oriented tree.

## Independent checks

[Checks.swift](Sources/Explore/Checks.swift) tries every root of all 1,024
simple undirected graphs on five vertices. Exactly 625 of the 5,120
attempts succeed. An independent all-pairs distance matrix verifies subtree
membership, heights, depths, sums, common ancestors and pair distances.
A 4,097-vertex chain crosses a power-of-two boundary in the jump table.
Additional checks cover a forward-only binary tree, a subtree index, missing roots, empty and singleton
graphs, wrong orientations, parallel edges, loops and disconnected inputs.
