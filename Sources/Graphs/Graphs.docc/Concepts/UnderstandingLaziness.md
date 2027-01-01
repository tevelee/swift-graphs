# Understanding Laziness in Swift Graphs

Trace the work behind one result, resume a search and decide what to cache.

## Follow two requests through a search

Imagine eight consecutive forks in a road. Each fork offers two equally fast
routes to the next junction. The map has just 25 vertices and 32 edges, but
there are 2⁸ = 256 shortest paths from start to finish.

Run `swift run LazyDemand` with the default traits. The observer counts
vertices examined by Dijkstra separately from paths reconstructed for the caller.

@Snippet(path: "Graphs/Snippets/LazyDemand")

| Operation | Search work | Total paths reconstructed |
| --- | --- | --- |
| Create the query and its iterator | None | 0 |
| Ask for the first path | Find all optimal predecessors through the destination's cost level | 1 |
| Ask the same iterator for another path | Reuse the predecessors and resume backtracking | 2 |
| Read two paths from the original sequence | Start another search with a fresh iterator | 4 |

There are two reasons the first request can be expensive. Dijkstra needs to
settle the best cost, and other vertices at that cost might still lead to
the destination through zero-cost edges. Finishing the level finds those
ties. Keeping the optimal incoming edges lets the iterator postpone building
each route's vertex and edge arrays.

## Know which work you are deferring

A graph can generate edges on demand, an algorithm can yield answers on demand,
and Swift can defer transformations of those answers. You can combine all three.

```swift
import Graphs

var opened: [Int] = []
let moves = LazyIncidenceGraph { (position: Int) -> [Int] in
    opened.append(position)
    return [[1, 2], [3], [3], []][position]
}
let routes = moves.lazy.allShortestPaths(from: 0, to: 3)
let viaTwo = routes.filter { $0.vertices.contains(2) }.map(\.vertices)
precondition(opened.isEmpty)
precondition(Array(viaTwo.prefix(1)) == [[0, 2, 3]])
precondition(Set(opened) == [0, 1, 2])
```

- **Edges.** ``LazyIncidenceGraph`` calls the neighbor rule when the algorithm
  asks for a row. A rule can still build a whole array for that row. For
  algorithms that require a vertex list, add a finite domain with `withVertices(_:)`.
- **Answers.** ``IncidenceGraph/lazy`` selects algorithms with incremental results.
  Here BFS explores the parents of the destination before yielding a tied path.
  Stored graphs offer the same queries.
- **Transformations.** The lazy `filter` and `map` ask for another path only when
  the consumer needs one. `Array` consumes the prefix and keeps the selected vertices.

## Take a prefix of a search

Built-in searches already produce visits on demand. A Dijkstra visit follows
the scan of the current vertex’s outgoing edges. The current distance is
final, but a label for another vertex may still improve.

```swift
import Graphs

let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 2, 9), (1, 2, 1)])
let visits = roads.search(from: 0, using: .dijkstra())
let nearest = visits.map(\.currentVertex).prefix(2)
precondition(Array(nearest) == [0, 1])
```

This includes the source. Filtering before the prefix can request more
visits. Keeping the transformed sequence and iterating twice repeats
the search. Collect the prefix once if you need it again.

Keep the query's lazy type when passing it to a helper. If your helper accepts
only `some Sequence`, Swift's ordinary `map` and `filter` can build arrays.
Use `.lazy` inside that helper or require `LazySequenceProtocol` to preserve
deferred transformations.

## Put the limit in the right place

| Expression | What it asks for |
| --- | --- |
| `routes.filter(isOpen).prefix(2)` | The first two open routes, inspecting as many candidates as necessary |
| `routes.prefix(2).filter(isOpen)` | The open routes among the first two candidates |
| `routes.first(where: isOpen)` | A single match, or `nil` after exhausting the candidates |
| `Array(routes).prefix(2)` | Every route up front, followed by a slice of the array |

When no candidate matches, even a request for one match can exhaust the stream.
Use a traversal policy to constrain the search itself. A limit on expansions
can interrupt the search before it establishes the complete set of optimal
predecessors. In that case the built-in tied-path queries yield no paths.
An empty sequence alone cannot distinguish interruption from an unreachable
destination.

For a single matching route, pass the predicate to `first(where:)`.

```swift
import Graphs

let roads = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
let route = roads.lazy.allShortestPaths(from: 0, to: 3)
    .first { $0.vertices.contains(2) }
precondition(route?.vertices == [0, 2, 3])
```

On the eight-fork map, filtering an array of all routes runs the predicate
256 times before `prefix(2)`. With `graph.lazy`, a predicate that accepts
every route runs only twice to produce the same pair.

## Budget for the first element

The benefit of stopping early depends on what the algorithm can finish independently.

| Query | Before the first result | What stopping early can save |
| --- | --- | --- |
| `lazy.allShortestPaths(from:to:)` | BFS finishes the destination level | Reconstructing the other minimum-hop routes |
| `lazy.allShortestPaths(from:to:weight:)` | Dijkstra finishes the optimal cost level | Enumerating the other minimum-cost simple paths |
| `lazy.connectedComponents()` | DFS indexes incoming edges and explores one component | Traversing the other components |
| `lazy.stronglyConnectedComponents()` | Tarjan reaches the first component it can close | Finishing the remaining DFS work |
| `lazy.topologicalGenerations()` | Kahn scans all edges to count incoming edges and processes the first batch | Releasing later batches and checking for a remaining cycle |
| `lazy.cliques()` | Bron–Kerbosch indexes adjacency and finds one maximal clique | Exploring the remaining branches |
| `lazy.shortestDistancesForAllPairs(repeating:)` | Run one distance search | Searching from the remaining sources |
| `lazy.shortestPathsForAllPairs(repeating:)` | Run one search with predecessor storage | Building predecessor trees for the remaining sources |

A prefix bounds the number of results delivered. Memory also depends on the
graph, search frontier and retained state. For example, an all-pairs iterator
can retain up to O(V + E) space to reuse single-pass outgoing rows across sources.
Collecting every distance row can keep O(V²) distances.

## Resume, repeat or save

- **Resume** by keeping the iterator and calling `next()`. A loop that exits
  with `break` stops requesting results. Keep the iterator yourself if the next
  screen needs to continue from that position.
- **Repeat** by creating a fresh iterator. The built-in lazy queries start
  independent searches. Keep the graph, costs and predicates stable and make
  sure the underlying inputs support another traversal. A single-pass source
  may already be exhausted.
- **Save** a prefix with `Array` for repeated display. Save optimal predecessors
  with `recordingAllPredecessors()` to ask about several destinations from one
  origin. For caching across requests, see <doc:ReusingResults>.

Attach `observing` to a lazy path, component or clique sequence before
transforming it. An observer can see rejected candidates too. For all-pairs
rows, observe the strategy passed to `repeating:`. See <doc:ObservingAlgorithms>.

## Keep cancellation around the consumer

Consume results inside `withTaskCancellation` so the cancellation checks cover
the work performed by iteration. Returning the sequence from the closure
would leave that work for later.

```swift
import Graphs

let network = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
let sources = try network.withTaskCancellation { graph in
    let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())
    return Array(rows.prefix(2).map(\.source))
}
precondition(sources.count == 2)
```

Cancellation ends row iteration and discards the row in progress.
Use an individual row's completion flag or status to detect search limits.
Stopping after two rows tells you nothing about reachability from later sources.

## See Also

- <doc:LazyQueries>
- <doc:GraphConcepts>
- ``AlgorithmResults``
