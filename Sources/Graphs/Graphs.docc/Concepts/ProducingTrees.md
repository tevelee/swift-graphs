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
| A source | `graph.searchTree(from: s)` | Depth-first parents, matching `search(from:)` |
| A source and a search policy | `graph.searchTree(from: s, using: .bfs())` or `.dfs()` | Discovered vertices, including the frontier |
| A weighted search | `graph.searchTree(from: s, using: .dijkstra(weight: .value))` | Settled vertices with a final parent, even under a budget |
| Several starting vertices | `graph.searchForest(fromAnyOf: sources)` | Vertices grouped by the nearest source in hops |
| Selected parent edges | `IndexedRootedTree(root: s, edges: chosen, in: graph)` | The root and the edges that form a tree from it |
| A complete single-source result | `saved.bound(to: graph).tree()` | One chosen route to each reachable vertex |
| A graph expected to be a tree | `graph.rooted(at: s)` | The whole graph, if valid with that root |
| A graph expected to be a forest | `graph.rootedForest()` | One tree per component, including isolates |
| A known hierarchy | `tree.indexed(throughDepth: 3)` | The first four levels |

Core provides tree construction, BFS and DFS. Weighted search strategies
require Pathfinding. All the indexed trees use hashable
vertices. The search and predecessor operations also require equatable edge
descriptors to distinguish a chosen edge from a rejected parallel edge.

## Follow one route or total them all

For one destination, `spanning.path(to: "C")` follows incoming edges to the root
and returns a ``GraphPath`` in travel order. Its edges are exactly the ones selected,
even if the original graph has parallel links. The path to the root has zero
edges. On a subtree the route starts at the new root and destinations outside
that branch return nil.

On any bidirectional tree, `parentEdge(of:)` reads the last link and
`ancestors(of:)` walks upward lazily. For C in the spanning tree, the first two
ancestors are A and B. Use `prefix(2)` to stop there.

For every destination, `pathValues(initial:extending:)` shares the work along
common prefixes. The spanning tree gives B a cost of 3, then A gets 3 + 2,
then C gets 5 + 1. Each edge contributes once. A rooted forest with a topological order also
supports this operation, even with only outgoing edges. Cutting a parent
edge restarts the initial value at the newly exposed root. An isolate gets
the initial value as well. To accumulate
in the other direction, use `subtreeValues(initial:combining:)` as shown in
<doc:RootedTrees>.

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

## Keep only final weighted routes

The museum is nine minutes from home by direct bus. Changing at the park
cuts the trip to three minutes. When can the tree commit to a route?

```text
Home ─────9─────► Museum
  │                 ▲
  1                 2
  ▼                 │
 Park ──────────────┘
  │
  5
  ▼
Harbor
```

Run `swift run SettledTree` with the default traits.

@Snippet(path: "Graphs/Snippets/SettledTree")

The first call expands Home and Park. The search has improved the museum’s
cost to three, but the museum is still waiting in the priority queue. Only
Home and Park have settled. The second call bounds cost instead of work.
The museum settles within the limit. The harbor would cost six, so it stays
outside the tree.

| Strategy | What fixes a vertex’s parent? |
| --- | --- |
| `.bfs()` | First discovery, including the unexpanded frontier |
| `.dfs()` | Accepted discovery, updated if a shallower route reopens the vertex |
| `.dijkstra(weight:)` and `.uniformCostSearch(weight:)` | Settlement at the final cost |
| `.dial(maximumEdgeWeight:weight:)` and `.zeroOneBFS(weight:)` | Settlement from the buckets or deque |

Siblings in a weighted search tree follow settlement order. The tree itself
iterates in preorder. Equal-cost alternatives can lead to different choices of
parent between strategies. Each reachable vertex in the tree has just one
chosen route. To query distances as well, save the source row instead.

### Supply a settling strategy

A custom single-source strategy can adopt ``SearchTreeAlgorithm`` and reuse
its default implementation if the search returns a ``SettledSearch`` on the
same graph with equatable edges. Emit the source first with no predecessor.
Emit each other vertex once, after its parent, with its final incoming edge.
The implementation consumes the visits once and requires no vertex list.
A search that yields tentative visits or reopens settled vertices cannot rely
on this contract.

### Index edges chosen by a custom search

When a search changes its mind about a parent, keep the final edge into each
non-root vertex. Pass those edges to ``IndexedRootedTree`` once the choices
are final. For example, the rider below chooses to change at the park even
though the network also has a direct service.

```swift
let lines = InlineGraph(edges: [("Home", "Museum"), ("Home", "Park"), ("Park", "Museum")])
if let first = lines.edge(from: "Home", to: "Park"),
    let second = lines.edge(from: "Park", to: "Museum"),
    let tree = IndexedRootedTree(root: "Home", edges: [second, first], in: lines)
{
    print(Array(tree.vertices())) // ["Home", "Park", "Museum"]
}
```

The selection can arrive in any order. Sibling order follows the input.
The initializer reads the endpoints of the chosen edges without enumerating
vertices or searching for the edges again. Supply live descriptors, oriented
from parent to child. A missing endpoint, a second parent, a cycle or a
disconnected selection gives `nil`. An empty selection keeps just the root.
Use `rooted(at:)` when the entire graph must form the tree.

## Divide a network among stations

`roads.searchForest(fromAnyOf: stations, using: .dijkstra(weight: .value))`
runs one search and indexes the winning route to each settled vertex.
Use `forest.tree(containing: stop)?.root` to find the station serving a stop,
or iterate `forest.trees` to compare the number of stops served by each station.
The search strategy breaks ties. A budget can leave some stations unsettled.

A traversal rule that depends on the origin can send a route through a stop
won by another station. There is no single parent for that stop that preserves
both routes. The forest query returns `nil` in this case. Use
`search(fromAnyOf:using:).settledPaths()` to query those routes individually.

## Reuse a shortest-path result

``BoundPaths`` offers two ways to inspect chosen predecessors.

- `makePredecessorGraph()` builds a mutable keyed graph with distances as vertex values and
  the original edge descriptors as edge values.
- `tree()` indexes the saved parents directly. It keeps original edge
  descriptors, orders siblings by the saved or original vertex list and reads no adjacency
  rows to find routes. Query `distance(to:)` on the saved result for route cost.

Both operations need an order that lists each vertex with a finite saved
distance exactly once. If a reachable leaf is missing or a vertex appears
twice among the reachable vertices, both operations return `nil`.

For a single-pass vertex list, the built-in strategies keep the original
order with the saved result. You can build both projections from one
search. Rows from `lazy.shortestPathsForAllPairs(repeating:)` share that order, as do
rows you extract from an all-pairs table with `table.shortestPaths(from:)`.

If your own strategy reads the list once, keep the vertices in their original
order, including any duplicates. Pass that array as `vertexOrder:` when
you create a complete ``SingleSourceShortestPaths`` or ``AllPairsShortestPaths``
result. The table shares one array across all source rows.

With a saved order, you can bind the row to an incidence graph that only
resolves the selected edges and supplies outgoing rows. Neither projection
opens those rows. If you omit the order, each projection asks the bound
graph for its vertex list. If neither source supplies an order, both return
`nil`. You can still reconstruct a single path with `path(to:)`.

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

Use `forest.edge(from:to:)` to look up the selected link between two stations.
If two roads connect the same stations, the forest keeps just the chosen road.
For equatable edge descriptors, `forest.contains(edge:)` checks that choice and
`source(of:)` and `destination(of:)` return nil for the rejected road. Undirected
graphs can also distinguish parallel roads by their link identities. For directed
graphs without descriptor equality, only the ordered endpoints can be checked.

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

Use `graph.rootedForest()` to index the whole hierarchy. Query `forest.heights()`
or build one `forest.ancestorIndex()` for all roots. Vertices in separate trees
have no common ancestor. Both ``IndexedForest`` and ``IndexedRootedForest``
expose `trees` in component order and `tree(containing:)` for a single vertex.

An undirected component takes its first listed vertex as root. To choose
another root in a connected tree, call `rooted(at:)`. In a directed forest each
component must already point away from one root. A cycle or a second parent
invalidates the forest. An empty graph gives an empty forest.

## Find the stops every route requires

A visitor can take the lift or the stairs to the hall. From there the gallery
leads to the terrace. Closing the lift still leaves a route to the gallery.
Closing the hall cuts off both the gallery and the terrace.

```text
Routes                              Dominator tree
       Entrance                         Entrance
       /      \                       /    |     \
     Lift    Stairs                 Lift Stairs  Hall
       \      /                                    |
         Hall                                   Gallery
          ↕                                        |
       Gallery                                  Terrace
          ↓
       Terrace
```

Run `swift run RequiredStops` with the default Connectivity trait.

@Snippet(path: "Graphs/Snippets/RequiredStops")

A discovery tree picks one way to reach the hall. The ``DominatorTree``
records what all routes have in common. Its parent for the hall is the
entrance, even though no direct link connects them. These new edges
represent immediate dominance. Keep vertex maps from the input graph
and use the original graph for travel costs.

The entry dominates itself. For strict dominance use `isAncestor(_:of:)`.
A subtree includes the removed vertex and all the places that become
unreachable. A vertex that was never reachable has no subtree. To find the
last stop required for two destinations, use `lowestCommonAncestor(of:and:)`.

Now open an entrance directly into the gallery. The two entrances are roots
of the dominator forest. The hall is a third root because visitors can reach
it without passing through either particular entrance. The terrace still
requires the gallery. A single shared DFS visits each reachable vertex once,
even when the second entrance was already reachable from the first.

Filtering the original dominator tree answers a different question.
For example, `required.filterVertices { $0 != "Entrance" }.roots()` lists
the lift, stairs and hall, which were directly under the entrance in the
original hierarchy. Changing where visitors can start requires computing
dominance from the new entries.

Supply valid entries and a finite reachable region. The iterative strategy
reads the reachable rows once in depth-first order. It then intersects
the predecessor chains in reverse finish order, repeating until the parents
stop changing. A cycle can reveal a route around an earlier candidate.
Observe the initial search with `.iterative().observing(.vertexDiscovered)`.

## Work and storage

| Operation | Expected work | Additional storage |
| --- | --- | --- |
| Search tree | Search plus linear work in discoveries or settlements | Linear in included vertices, plus search state |
| Saved predecessor tree | Linear in listed vertices | Linear in reachable vertices |
| Rooted or unrooted forest | Linear in vertices and edges | Linear in vertices |

These bounds assume constant-time endpoint and hash table operations.
A forest shares discovery state across components. Each returned tree retains
its base and its own index. A subtree shares its tree's index. See
<doc:RootedTrees> for ancestor queries and aggregation.
