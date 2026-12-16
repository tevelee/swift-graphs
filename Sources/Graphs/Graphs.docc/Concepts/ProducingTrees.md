# Choose a tree from a graph

Compare routes, inspect a branch of a search, and keep every component of a spanning forest.

A network connects four stations. Riders care about transfers and travel time.
The operator wants to connect all stations at the lowest total cost.
Each question picks a different tree from the same five links.

```text
          S
        / | \
      3/  |4 \9
      /   |   \
     B──2─A──1─C
```

| Objective | Route from S to C | Hops | Route cost | Total tree cost |
| --- | --- | ---: | ---: | ---: |
| Fewest hops from S | S → C | 1 | 9 | 16 |
| Lowest travel cost from S | S → A → C | 2 | 5 | 8 |
| Lowest cost to connect the network | S → B → A → C | 3 | 6 | 6 |

Run `swift run --enable-all-traits ThreeTrees` to compare them. This example uses
Pathfinding for Dijkstra and Optimization for the minimum spanning tree.

@Snippet(path: "Graphs/Snippets/ThreeTrees")

The three results above are all instances of ``IndexedRootedTree``. Each has a root, a parent edge
for every other vertex, and a preorder in which a whole branch is contiguous.
The tree keeps the original descriptors, so a cost or property map keyed by
road edges works on the edges of a branch. Keep the underlying topology stable.

## Choose a starting point

| Starting point | Operation | What the tree covers |
| --- | --- | --- |
| A source and a search policy | `graph.searchTree(from: s, using: .bfs())` or `.dfs()` | Discovered vertices, including the frontier |
| A complete single-source result | `saved.bound(to: graph).predecessorTree()` | One chosen route to each reachable vertex |
| A graph expected to be a tree | `graph.rooted(at: s)` | The whole graph, if valid with that root |
| A graph expected to be a forest | `graph.rootedForest()` | One tree per component, including isolates |
| A known hierarchy | `tree.indexed(throughDepth: 3)` | The first four levels |

All these operations work with the core library. The algorithm used to select
edges may require an additional trait. All the indexed trees use hashable
vertices. The search and predecessor operations also require equatable edge
descriptors to distinguish a chosen edge from a rejected parallel edge.

## Keep the frontier of an implicit search

How much of an infinite graph do two expansions reveal? Run
`swift run DiscoveryTree` to see which rows the algorithm reads.

@Snippet(path: "Graphs/Snippets/DiscoveryTree")

Breadth-first search expands 1 and 2. Vertices 3, 4 and 5 are already
discovered. The tree keeps them without generating their outgoing edges.
Vertex 3 is a leaf of the result even though it has two children in the
original graph. The tree lists descendants together in preorder. To see the
original discovery order, attach an observer to the strategy.

```swift
var discoveries: [Int] = []
let tree = numbers.searchTree(
    from: 1,
    using: .bfs().stoppingAfterExpanding(2)
        .observing(.vertexDiscovered) { discoveries.append($0) }
)
// discoveries == [1, 2, 3, 4, 5]
```

A search needs a valid source and can run without a vertex list. Give an
unbounded search a stopping condition. If a budget prevents the first
discovery, the result is `nil`. Discovering only the source gives a singleton.
A cancelled task using `withTaskCancellation` throws and discards the result.

Depth-first search naturally groups descendants. The tree records a subtree
boundary when a vertex finishes. With `.withinDepth(2, revisiting: .whenShallower)`,
a vertex may later acquire a different parent. The tree uses the last accepted
parent and orders siblings by first discovery. Observers still see every visit.
Repeated discoveries spend the configured budget.

## Reuse a shortest-path result

``BoundPaths`` offers two ways to inspect chosen predecessors.

- `tree()` builds a mutable keyed graph with distances as vertex values and
  the original edge descriptors as edge values.
- `predecessorTree()` indexes the saved parents directly. It keeps original edge
  descriptors, orders siblings by the base vertex list and reads no adjacency
  rows to find routes. Query `distance(to:)` on the saved result for route cost.

The direct index uses the final predecessor for each vertex. A tentative route
to C costing 9 can be superseded by one costing 5. Collecting every successful
relaxation would keep both incoming edges. If the search was interrupted,
there is a reachable negative cycle, or the parents fail to form a tree
rooted at the source, the index returns `nil`.

A shortest-path tree preserves routes from its source. In the example the tree
path between B and C via S costs 8 when traversed in either direction. The
original B → A → C costs 3. Start another search at B to answer that question.
For tied routes, see <doc:ReusingResults>. The entire optimal predecessor
relation can have multiple parents and even zero-cost cycles.

## Keep the links without choosing a root

A spanning tree connects stations without assigning parents. Run
`swift run --traits Optimization SpanningForest` to follow the selected links
in either direction and choose a root later.

@Snippet(path: "Graphs/Snippets/SpanningForest")

The island has no roads. A single tree cannot cover the whole network,
so `roads.minimumSpanningTree(weight: .value)` returns nil. The
``MinimumSpanningForest`` spans both components. The mainland needs two
links costing 5 in total. The island contributes a singleton with cost zero.
Use `forest.treeCount` to count components or `forest.rootedForest()` to
choose a root for each.

Giving Prim a starting vertex limits coverage to its component. The
``MinimumSpanningTree`` it returns has no designated root. You can follow
C → B → A or choose any station on the mainland as the root. Both result
types retain the original graph and expose `totalWeight`, `vertices()`
and `edges()`. Each link appears once in `edges()` and in both directions
in the undirected incidence rows.

When the graph already has the desired undirected edges, call
`graph.tree()` for a single connected tree or `graph.forest()`
for all components. Both require symmetric incidences. A loop, parallel pair
or cycle fails validation. An empty graph gives an empty forest.

Both ``IndexedTree`` and ``IndexedRootedTree`` conform to ``Tree``.
The first exposes both incidences of each link. The second conforms to
``RootedTree`` and exposes each parent-to-child edge. Both retain the
original vertex and incidence descriptors.
A path from C to A reverses the stored B → C link. The returned edges point
along the trip, so the same property maps work in both directions. For repeated paths, call `tree()` on the spanning tree once.
Its DFS index finds each path in time proportional to its length. It also computes
`distanceSums()` for every station without requiring a root from the caller.

## Orient each component

Use `graph.rootedForest()` to get an array of rooted trees directly.
An undirected component takes its first listed vertex as root. To choose
another root in a connected tree, call `rooted(at:)`. In a directed forest each
component must already point away from one root. A cycle or a second parent
invalidates the forest. An empty graph gives an empty array.

## Work and storage

| Operation | Expected work | Additional storage |
| --- | --- | --- |
| Search tree | Search plus linear work in discoveries | Linear in discovered vertices, plus search state |
| Saved predecessor tree | Linear in listed vertices | Linear in reachable vertices |
| Rooted or unrooted forest | Linear in vertices and edges | Linear in vertices |

These bounds assume constant-time endpoint and hash table operations.
A forest shares discovery state across components. Each returned tree retains
its base and its own index. A subtree shares its tree's index. See
<doc:RootedTrees> for ancestor queries and aggregation.
