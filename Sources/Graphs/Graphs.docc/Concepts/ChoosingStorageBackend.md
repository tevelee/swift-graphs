# Choosing a Storage Backend

Pick the right vertex and edge storage for the graph's shape and access pattern.

## Overview

``AdjacencyList`` is the concrete, general-purpose configuration. Its expert
counterpart is generic over storage:

```swift
public struct StorageBackedAdjacencyList<
    VertexStore: VertexStorage,
    EdgeStore: EdgeStorage,
    VertexPropertyStore: MutablePropertyMap,
    EdgePropertyStore: MutablePropertyMap
>
```

The ``AdjacencyList`` alias selects `OrderedVertexStorage`, cached
`OrderedEdgeStorage`, and dictionary-backed property storage. It is a safe
baseline for general use: insertion-ordered iteration and efficient incoming-
edge queries.

Use a different backend when the graph's shape or access pattern makes that default a poor fit.

## Vertex storage

### OrderedVertexStorage *(default)*

Insertion-ordered, hash-indexed vertex set. Use unless you have a specific reason not to.

## Edge storage

The library ships four edge backends, each optimized for a different workload.

### OrderedEdgeStorage *(default)*

General-purpose `OrderedSet`-based storage. Good for mixed read/write workloads on graphs that grow and shrink over time. Insertion-ordered edge iteration.

### CSREdgeStorage

Compressed Sparse Row: edges grouped by source vertex in flat arrays with row offsets. Excellent cache locality for outgoing-edge iteration — the dominant access pattern for shortest-path, traversal, and centrality algorithms.

**Use when:**
- The graph is mostly read after construction (analytics, batch algorithms).
- You run many traversals over a static or rarely-mutated topology.
- Edge count is large and you want compact memory.

**Avoid when:** the graph mutates heavily after construction. CSR's flat layout is not append-friendly compared with the ordered backend.

### COOEdgeStorage

Coordinate format: parallel `(source, destination)` arrays with tombstones for deletes. The simplest backend; serves well as an interchange format and for builders that ingest edge lists.

**Use when:** you are bulk-loading from an edge list, exporting to a tabular format, or you want the absolute minimum per-edge overhead and don't need ordered incoming-edge lookups.

### BinaryEdgeStore

Per-vertex `(left, right)` child slots. With this store, the adjacency list
conforms to ``MutableBinaryIncidenceGraph``. An ordinary insertion fills the
left slot first, then the right slot and replaces the right child if both
slots are full. Use a positional write to choose the slot explicitly.

```swift
var tree = StorageBackedAdjacencyList(edgeStorage: BinaryEdgeStore())
let root = tree.addVertex()
let child = tree.addVertex()
tree.setRightNeighbor(of: root, to: child)
precondition(tree.leftNeighbor(of: root) == nil)
```

**Use when:** modelling binary trees or any structure where every vertex has at most two outgoing edges with positional meaning.

## Adding incoming-edge caching

``BidirectionalGraph`` (queries like `incomingEdges(of:)`) is not free for every backend — `OrderedEdgeStorage` and `CSREdgeStorage` only track outgoing edges natively. Wrap any compatible edge store with ``CacheInOutEdges`` to add O(1) reverse lookups, paid for by extra memory and write cost:

```swift
let graph = StorageBackedAdjacencyList(
    edgeStorage: OrderedEdgeStorage().cacheInOutEdges()
)
```

The default adjacency list uses this wrapper. A client store can also keep its own full-edge sequence. For example, if `ArrayEdgeStore.edges()` returns `[Int]`, the cached graph still returns that array.

```swift
var graph = StorageBackedAdjacencyList(edgeStorage: ArrayEdgeStore().cacheInOutEdges())
let a = graph.addVertex()
let b = graph.addVertex()
graph.addEdge(from: a, to: b)
let all: [Int] = graph.edges()
precondition(Array(graph.incomingEdges(of: b)) == all)
```

The cache builds its incoming and outgoing ordered sets in the order of the base store’s `edges()`. Subsequent insertions append to the affected buckets and removals preserve the order of surviving edges. Binary stores keep outgoing edges in child order so inorder traversal visits the left subtree first.

## Migrating generic edge storage clients

A store can now return three different sequences. `S.Edges` describes the whole
store. An incidence query can return a slice or a cached bucket even if the
store lists its edges in an array. This is a source change for generic callers
that used `S.Edges` as the return type of either query.

Return the sequence for the direction the helper reads.

```swift
func outgoing<S: EdgeStorage>(_ store: S, at vertex: S.Vertex) -> S.OutgoingEdges {
    store.outgoingEdges(of: vertex)
}

func incoming<S: EdgeStorage>(_ store: S, at vertex: S.Vertex) -> S.IncomingEdges {
    store.incomingEdges(of: vertex)
}
```

If the helper needs the same concrete collection, add
`where S.IncomingEdges == S.Edges` or `where S.OutgoingEdges == S.Edges`
for the direction it uses. Existing conformers returning one collection for
all three queries can keep their declarations. Both associated types default
to `Edges`.

## Property maps

By default, properties are stored in `DictionaryPropertyMap<Key, Values>`. The same pluggability applies — provide a custom ``MutablePropertyMap`` to back properties by an array (when descriptors are dense integer ids), a database, or any other store. See <doc:PropertiesAndPropertyMaps>.

## Quick decision table

| Workload                                  | Recommended edge store                            |
|-------------------------------------------|---------------------------------------------------|
| General-purpose, mixed read/write         | `OrderedEdgeStorage().cacheInOutEdges()` (default)|
| Static graph, heavy traversal workload    | `CSREdgeStorage` (+ `cacheInOutEdges` if needed)  |
| Bulk loading from edge list / interchange | `COOEdgeStorage`                                  |
| Binary trees                              | `BinaryEdgeStore`                                 |

## Topics

### Related

- <doc:PluggableArchitecture>
- <doc:ChoosingGraphType>
- <doc:PropertiesAndPropertyMaps>
