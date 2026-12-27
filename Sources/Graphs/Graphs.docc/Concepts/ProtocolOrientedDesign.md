# Protocol-Oriented Design

Choose the smallest graph capability that answers a question, then decide which work belongs to the strategy.

## Overview

A build system can generate the tasks that follow a given task. That is
enough to find a route from compilation to linking. Sorting the whole project
also requires the tasks that no other task reaches, such as an independent lint
check. Supply them with `withVertices(_:)`.

@Snippet(path: "Graphs/Snippets/LazyTasks")

Both graphs have the same descriptors. Only the second promises to enumerate
every vertex. The compiler can check that promise when you choose a strategy
such as Kahn's topological sort.

## Protocol hierarchy

``Graph`` names a vertex descriptor and an edge descriptor. A conformance
alone imposes no storage, equality, hashing or enumeration requirements.
See <doc:GraphConcepts> for the operations and default counts.

| Capability | What a generic caller can rely on |
| --- | --- |
| ``IncidenceGraph`` | Outgoing edges and both endpoints of an edge |
| ``BidirectionalGraph`` | All incidence operations plus incoming edges and total degree |
| ``VertexListGraph`` and ``EdgeListGraph`` | Independent enumerations, each with a count, and `contains(vertex:)` for `Equatable` vertices |
| ``AdjacencyGraph`` | The destination of each outgoing edge, without the edges themselves |
| ``EdgeLookupGraph`` | One edge for a pair of endpoints, if present. Every graph and view in the library has it when its vertices are `Equatable` |
| ``UndirectedIncidenceGraph`` | An identity shared by opposite orientations and a check for whether both are exposed |
| ``BinaryIncidenceGraph`` | Separate left and right positions, each of which can be empty |
| ``BipartiteGraph`` | Two declared partitions with membership lookup, including isolated vertices |

A bidirectional graph can contain one-way roads. A search from a destination
uses `reversed()` to follow those roads backward. An undirected view instead
lets the search follow each road in either direction. On a filtered view,
`exposesBothIncidences` determines whether a query can still use undirected
semantics. Checking the conformance alone is insufficient.

### Structure with stronger guarantees

- ``DirectedAcyclicGraph`` guarantees the absence of directed cycles.
  ``TopologicallyOrderedGraph`` also lists the vertices and supplies an order
  that you can traverse in either direction. Use `acyclicView()` to validate
  an order once and reuse it across passes.
- ``Forest`` allows separate trees and isolates. ``Tree`` adds nonempty,
  connected coverage. ``RootedForest`` also refines ``DirectedAcyclicGraph``
  and gives each vertex at most one parent. ``RootedTree`` combines the two
  refinements and supplies a root.
- A rooted tree can generate children on demand. Walking toward a parent
  additionally requires ``BidirectionalGraph``. Indexing a finite tree
  supplies those incoming edges. See <doc:ProducingTrees>.

### Reading and changing data

To display an edge’s stored value, accept an ``EdgeValuedGraph``. The two
type arguments name the vertex and edge descriptors. The same label
function works for roads that store travel times or route names.

```swift
func label(_ edge: KeyedEdge<String>, in graph: some EdgeValuedGraph<String, KeyedEdge<String>>) -> String {
    String(describing: graph[edge])
}

let roads = WeightedGraph<String, Int>(edges: [("A", "B", 7)])
if let road = roads.edge(from: "A", to: "B") {
    print(label(road, in: roads.reversed()))  // 7
}
```

``VertexPropertyGraph`` and ``EdgePropertyGraph`` expose separate read
subscripts. ``PropertyGraph`` combines them. A function reading a toll needs
only the edge side. A function accepting a ``CostDefinition`` can also read a
stored value, an external map or a closure.

A generic base can provide both subscripts through the two individual
protocols. Its acyclic view, indexed trees and forests, and minimum spanning
trees and forests then conform to ``PropertyGraph`` without requiring a
separate declaration on the base.

The mutation protocols follow the same split. ``VertexMutableGraph`` and
``EdgeMutableGraph`` combine in ``MutableGraph``. A
``MutableVertexPropertyGraph`` supports vertex mutation and writable vertex
properties. ``MutableEdgePropertyGraph`` does the same for edges.
``MutablePropertyGraph`` combines both. A computed edge property can be
read even when the underlying graph has no writable edge properties.

A property map can also own the working data for an algorithm. Here the
map uses a stop's index to store distances. The stop type needs no
`Hashable` conformance.

@Snippet(path: "Graphs/Snippets/DistanceMap")

## Requirements and default implementations

A protocol requirement is a customization point. For example, a graph with
collection-backed rows can inherit `outDegree(of:)` or supply a stored degree.
A generic caller constrained to ``IncidenceGraph`` uses the implementation
chosen by the conformance. For a graph you implement, `isSink(vertex:)` calls
that requirement. Adding a same-named `isSink` method to a concrete type does
not change calls made through the generic constraint.

On a ``LazyIncidenceGraph``, `isSink(vertex:)` can stop at the first neighbor
even when the row has no end. On filtered views, `isSink(vertex:)` and
`isSource(vertex:)` stop at the first visible edge. Proving that a row is
empty still requires reaching its end.

An extension can also restrict an operation to graphs with extra capabilities.
The built-in connectivity checks need all vertices. An explicit strategy
with its own vertex domain can run on a graph that supplies just outgoing
incidences and hashable vertices. See <doc:AddingAnAlgorithm> for a generic
client that checks this distinction.

## Conditional conformances on views

Ask which guarantees the transformation preserves. For example, a road
closure can disconnect a tree even though removing roads cannot create a
cycle in a directed graph.

| Transformation | What survives | What to watch for |
| --- | --- | --- |
| Compute a vertex or edge property | Original adjacency, endpoint lookup, partitions and binary positions when supplied by the base | Reading topology does not evaluate the property |
| Validate a topological order | Original rows, endpoint lookup, adjacency, partitions and binary positions | Rebuild after changing shared topology |
| Memoize incidences | Original partitions, binary positions and rooted structure | Invalidate cached rows when their inputs change |
| Order outgoing edges | Partitions, binary positions and rooted structure | An arbitrary sort can put the right child first |
| Reverse edges | Partitions, forest and tree shape, and a reversed topological order when available | Several children can become several incoming edges |
| Filter vertices or edges | Visible partition membership, surviving binary positions and a rooted forest when the base is rooted | The original root or the first parallel edge can disappear |
| Treat edges as undirected | The two declared partitions and the underlying tree of a rooted tree | Use the oriented edge's `base` to recover the original descriptor |

Derive a view's operations from the visible graph whenever a transformation
changes their answers. A filtered lookup must keep searching if the first
parallel edge is hidden. A computed property can forward the original lookup
directly. See <doc:Subgraphs> and <doc:ReusingResults>.

## See Also

- <doc:GraphConcepts>
- <doc:Architecture>
- <doc:AlgorithmInterfaces>
- <doc:PropertiesAndPropertyMaps>
