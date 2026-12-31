# Turn a selection into a subgraph

Keep exploring a route, a neighborhood or a cut with ordinary graph algorithms.

Suppose a route planner returns a path. You might want to find alternatives
among its stops, inspect only the links it used, or see who gets stranded
if every other link closes. Each question needs a different subgraph.

## Choose what survives

| Starting point | Operation | Vertices | Edges |
| --- | --- | --- | --- |
| A collection of vertices | `induced(by:)` | Selected vertices, including isolates | Every edge with both ends selected |
| A collection of edges | `induced(byEdges:)` | Endpoints of selected edges | Selected edges |
| A collection of edges, keeping all vertices | `retainingEdges(_:)` | Every original vertex | Selected edges |
| A rule on vertices | `filterVertices(where:)` | Vertices passing the rule | Every edge with both ends passing |
| A rule on incidences | `filterEdges(where:)` | Every original vertex | Incidences passing the rule |

When you have both rules, use `filtered(includeVertex:includeEdge:)`.
For a single rule, use `filterVertices` or `filterEdges`. This makes the choice
clear even when both descriptors are integers. If an edge rule comes from
an optional setting, pass it directly as `includeEdge`. A `nil` setting applies
just the vertex rule.

A selection of whole edges preserves a forest. For example, remove the
expensive links from a minimum spanning tree and count the remaining regions
with `network.retainingEdges(affordableLinks).treeCount`. A station with no
remaining links counts as a region of its own. Use `induced(byEdges:)` to
omit such stations. On a rooted tree, cutting a parent edge makes its child
a new root. On an undirected tree, selecting either incidence keeps both.

All three selection operations are available in Core. Each returns a view
with the same descriptors as the input graph. Selections consume their
input once. You can pass a path's vertices, an algorithm's edges, or a
sequence that generates descriptors as you iterate.

Print a view to check what it kept. Each line is a vertex with its remaining
edges, such as `A → B (1), C (9)`.

## A route and its chords

Three trails form a triangle. Walking the two short legs takes two minutes.
The direct trail takes nine. X has no trails.

```text
     B
  1 / \ 1
   A───C    X
     9
```

@Snippet(path: "Graphs/Snippets/RouteSubgraphs")

Run `swift run RouteSubgraphs` with the default traits. The example uses
Pathfinding for the shortest path and Connectivity to count components.

- **Region.** The shortest path visits C, B and A. Vertex induction retains
  the direct trail between C and A as a chord. All three links are available
  to a second search.
- **Route.** Edge induction keeps only CB and BA. The route itself is a tree.
  It can be walked backward, even though the path selected the reverse
  incidence of each stored trail.
- **Spanning subgraph.** Keeping the original vertices leaves X isolated.
  The result has two components. This is also the right choice when checking
  that a proposed set of spanning edges connects every original vertex.

An empty path from A to itself contains one vertex and no edges. Selecting
its vertices retains A and any self-loops at A. Selecting its edges gives
an empty graph. Retaining those edges leaves every original vertex isolated.

## Bound a graph with no vertex list

An integer can advance one or two steps. The rule has no last vertex.
Choose the six vertices in a problem window, or let breadth-first search
find the vertices within two hops.

@Snippet(path: "Graphs/Snippets/FiniteSelection")

Run `swift run FiniteSelection` to try both choices. The two-hop selection
includes 0 through 4. Although reaching those five vertices needs only
four discovery edges, the resulting graph contains seven edges. Induction
also keeps the other ways of getting from one selected vertex to another.

An ``InducedSubgraph`` always supplies a finite vertex list and an edge
list, even over a ``LazyIncidenceGraph``. Enumeration of
the selected vertices needs no outgoing rows. To enumerate edges, each
selected row must terminate. A predicate filter can restrict an implicit
graph but cannot by itself tell you which vertices to enumerate.

The last selection keeps the edge from 0 to 1. Reaching 4 requires an
intermediate vertex outside the selection, so 4 is isolated. The call
to `isConnected()` checks just the three selected vertices.

When you know **every** vertex of a finite lazy graph, you can instead
call `withVertices(_:)`. Include each vertex once, even isolated ones.
That view forwards all outgoing edges. Passing only the stops above
would leave edges to unlisted vertices, including 0 → 2.

## Inspect the boundary

The six-vertex window has three outgoing cut edges. These are 4 → 6,
5 → 6 and 5 → 7. Two edges share a destination. To find the two distinct
outside vertices, use `Set(outside)` with the preceding example.

Resolve the cut's descriptors on the **immediate base**. The cut edges
have an endpoint outside the view, so endpoint lookup in the view returns
`nil`. The two directions answer different questions on a directed graph.

```swift
let roads = WeightedGraph<String, Int> {
    ("A", "B", 2)
    ("B", "A", 5)
    ("B", "C", 3)
    ("C", "D", 7)
}
let district = roads.induced(by: ["B", "C"])
let incoming = district.edgesEntering().map { roads[$0] } // [2]
let outgoing = district.edgesLeaving().map { roads[$0] }  // [5, 7]
let capacity = outgoing.reduce(0, +)                      // 12
```

`edgesLeaving()` visits outgoing rows. `edgesEntering()` requires a
``BidirectionalGraph`` and visits incoming rows. On a symmetric undirected
graph either operation visits each crossing edge once, from opposite
directions. Loops never cross. On an edge-induced view, the immediate
base already retains only the selected edges. To inspect all links
crossing a route's stops, take the cut of the vertex-induced region on
the original graph.

## Share the result of a filter

A filtered view keeps its base graph and predicates. Passing a method such as
`schedule.isOpen` keeps the schedule alive for as long as the view needs it.
If the schedule also stores the view, that creates a reference cycle.
Capture just the set of closed stops instead, or take a snapshot while
the schedule is available.

```swift
import Graphs

final class Schedule {
    var closed: Set<String> = ["Park"]

    func isOpen(_ stop: String) -> Bool { !closed.contains(stop) }
}

let routes = InlineGraph(edges: [("Depot", "Park"), ("Depot", "School")])
let schedule = Schedule()
let morning = routes.filterVertices(where: schedule.isOpen).snapshot()
schedule.closed.removeAll()

let worker = Task.detached { Array(morning.successors(of: "Depot")) }
let stops = await worker.value
precondition(stops == ["School"])
```

The snapshot stores the selected incidences. It can cross tasks when its
vertex and edge descriptors are `Sendable`. A descriptor that refers to an
object still points to that same object.

Use `memoized()` to reuse rows while the rules are stable. Calling
`invalidate()` clears cached results and keeps the view and its predicates
available for the next read. Release all copies of the view and any saved
readers to let go of their captures.

## Edit a selection

Use `KeyedGraph(copying:)` to edit a selection that has stored values on
both vertices and edges. Here the local timetable changes a station name
and adds a return trip. The original timetable stays the same.

```swift
import Graphs

var trains = KeyedGraph<String, String, UInt>()
trains["A"] = "Depot"
trains["B"] = "Park"
trains["C"] = "Airport"
trains.addEdge(from: "A", to: "B", value: 5)
trains.addEdge(from: "B", to: "C", value: 12)

var local = KeyedGraph(copying: trains.induced(by: ["A", "B"]))
local["B"] = "West Park"
local.addEdge(from: "B", to: "A", value: 6)

precondition(local[from: "A", to: "B"] == 5 && local["C"] == nil)
precondition(trains["B"] == "Park" && trains[from: "B", to: "A"] == nil)
```

Choose the copy by the data you need to keep.

- `KeyedGraph(copying: view)` keeps both stored values, including optional values.
- `KeyedGraph(view, vertexValue: name, weight: .unit)` computes both values. See <doc:PropertiesAndPropertyMaps#Plan-a-route-while-editing-the-street-map> for a copy you can share across tasks.
- `WeightedGraph(view)` keeps edge values only. Use `WeightedGraph(view, weight: .unit)` to assign a cost to each edge instead.
- `InlineGraph(view)` keeps only the structure.

These copies preserve vertex order and outgoing edge order. Look up edges
again in the copy. An undirected edge becomes two directed ones. Named
properties and external maps stay separate.

## Keep order and identity straight

The first occurrence of each vertex determines its position in
`vertices()`. For edge induction this is the order in which you first
encounter endpoints, source before destination. `edges()` scans the
selected vertices in that order, then their outgoing rows in base order.
A symmetric edge appears once, in the first orientation encountered.
A loop contributes two incidences and one edge.

Pass descriptors from the graph on which you make the selection. For a
base with a vertex list, absent vertices are ignored. This also prevents
nested selections from bringing back previously hidden vertices.
For an implicit base without a vertex list, valid vertex descriptors are
the caller's responsibility. Keep topology and captured predicates stable
while using a view.

Vertex selection needs hashable vertices. Edge selection additionally
uses hashable edge descriptors or the identity of an
``UndirectedIncidenceGraph``. Repeating a selected edge doesn't duplicate it.
Parallel or reciprocal edges with distinct descriptors remain independent.
If your representation gives two directed edges equal descriptors, selecting
that descriptor keeps both occurrences. For individually selectable
parallel edges, use distinct identifiers such as those in ``KeyedGraph``.

Both incidences of a symmetric undirected edge share a selection.
If a filter has split a pair, the graph uses directed semantics. Selection
then distinguishes orientations by descriptor or, for unhashable
incidences, by identity and source. An induced region that removes every
split pair can be symmetric again. Use `filterEdges(where:)` when the
criterion itself should distinguish the two directions of an intact trail.

## Compose with other graph capabilities

The induced view preserves incoming incidence, declared bipartite sides,
vertex and edge properties, and stored edge values when available. It
provides endpoint lookup by scanning the selected source's outgoing row.
A cost defined specifically on the original graph can be used via
`district.costFromBase(cost)`. The cost still sees the original graph.
See <doc:PropertiesAndPropertyMaps> for caller-owned property maps.

Removing vertices can turn a tree into a forest. It preserves the
``DirectedAcyclicGraph`` guarantee. Restricting a
``TopologicallyOrderedGraph`` skips the absent vertices in the original
order. It can therefore expose two different orders.

```swift
let graph = WeightedGraph<Int, Int> {
    (0, 1, 1)
    (1, 2, 1)
    (2, 3, 1)
}
if let dag = graph.acyclicView() {
    let sub = dag.induced(by: [3, 1, 0])
    print(sub.vertices())                 // [3, 1, 0]
    print(Array(sub.topologicalOrder))    // [0, 1, 3]
}
```

Here `acyclicView()` uses Connectivity. For a base that promises only
acyclicity, a finite selection by itself provides no particular topological
order. Use `acyclicView()` on the selection when you need one.

## Account for the work

- **Construction.** For k supplied vertices, selection takes expected O(k)
  time and space plus up to one scan of a listed base to check membership.
  It can stop as soon as all vertices are found.
- **Iteration.** Each query scans the relevant base rows and can inspect
  hidden incidences. Cuts yield results lazily. Listing all internal edges
  or counting them scans each selected row once per query. When the base
  guarantees both incidences, listing streams the first incidence of each
  occurrence and tracks the retained identities. When a filter can split
  pairs, the iterator buffers the internal incidences to decide whether
  to emit every direction or just one per occurrence. This takes O(m)
  extra space for m internal incidences. If the base supplies single-pass
  rows, use `memoized()` before selection to share them with cut queries.
  For internal edges alone, `graph.induced(by: vertices).memoized()` shares
  rows across traversal, endpoint lookup, edge listing and counting. Sorting
  the outgoing rows before memoizing preserves the original listing order.
  You can also filter the selection before calling `memoized()`. When an
  edge predicate splits a pair, the surviving incidences follow selection
  order, including both orientations of any intact pairs. On single-pass
  input, memoize before the first lookup if you also plan to list the edges.
  On a lazy directed input, a partial listing can stop inside a row.
  Traversal can finish the row while the listing is paused.
  After eviction or invalidation the source must supply the row again.
- **Symmetry.** A filtered undirected graph can require an additional scan
  to determine symmetry. For a plain undirected view, expanding k supplied
  descriptors into both orientations takes expected O(k) time and space.
  Other representations can require searching destination rows.
  A selection keeps rows consumed by that search so that selecting a
  reverse incidence leaves it available for traversal. This can take
  space proportional to the rows searched. Use `memoized()` before
  selection if you need to repeat queries on other single-pass rows.
- **Ordering.** Enumerating a restricted topological order can visit the
  entire original order. Listing the selected vertices directly costs
  only the size of the selection.
