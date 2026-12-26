# Choosing a Storage Backend

Pick the right vertex and edge storage for the graph's shape and access pattern.

## Overview

Start with ``AdjacencyList`` for a mutable graph with insertion-ordered vertices
and edges. It indexes incoming and outgoing edges and stores properties in
dictionaries.

```swift
var graph = AdjacencyList()
```

With the `SpecializedStorage` trait, choose a named variant for compressed
rows, coordinate lists or binary child positions. Append `Indexed` to maintain
incoming and outgoing incidence indexes as you edit the graph.

```swift
typealias Routes = AdjacencyList.CSR.Indexed
var routes = Routes()
var links = AdjacencyList.COO()
var tree = AdjacencyList.Binary()
```

These names specialize the same ``StorageBackedAdjacencyList``. For example,
`AdjacencyList.CSR` is `AdjacencyListWithEdges<CSREdgeStorage<AdjacencyList.VertexDescriptor>>`.
Indexing preserves the underlying store's descriptors and their reuse rules.
The default list already has both indexes.

When a function uses a concrete graph, its nested vertex and edge types keep
the signature in sync with the chosen store. ``PathIn`` names the matching path
and works with every graph type.

```swift
func route(in roads: Routes, from start: Routes.Vertex, to end: Routes.Vertex) -> PathIn<Routes>? {
    roads.shortestPath(from: start, to: end)
}
```

### Choosing stores at construction

Use `with` when you already have a store or want to compose one. Swift
infers the vertex descriptor and both property maps. Append `.indexed()` to
an edge store to maintain both incidence indexes. The following two lists have
the same type.

```swift
let rows = AdjacencyList.CSR.Indexed()
let other: Routes = AdjacencyList.with(vertices: .ordered(), edges: .csr().indexed())
```

Omit `vertices` to start with empty ordered vertices.
Use `AdjacencyList.with(vertices: stops)` to keep indexed ordered edges
with a custom vertex store. Pass both stores to `AdjacencyList.with(vertices: stops, edges: links)`
when loading an existing graph. Every endpoint in `links` must belong to `stops`.
Name that combination with `AdjacencyListWithStores<StopStore, LinkStore>`.

For a custom edge store, use ``AdjacencyListWithEdges``. The property maps
use the corresponding vertex and edge descriptors as keys.

The edge-only initializer creates an empty vertex store, so start with an
empty edge store. Use ``StorageBackedAdjacencyList`` to supply matching
prepopulated stores, custom vertex descriptors or custom property maps.

### Bipartite lists

With the `BipartiteGraph` trait, `BipartiteAdjacencyList()` keeps its ordered
edge store. Use `BipartiteAdjacencyList.with(edges: .ordered().indexed())`
to add incidence indexes. With `SpecializedStorage` enabled as well, choose
`.csr()` or `.coo().indexed()` in the same call. Start with an empty store
and add each vertex to its partition before adding edges.

## Vertex storage

### OrderedVertexStorage *(default)*

A list of vertices in insertion order. Finding a vertex takes O(1) time, or O(log *k*) after *k* removals.
Use unless you have a specific reason not to.

## Edge storage

The library ships four edge backends. Enable the `SpecializedStorage` trait for
CSR, COO and binary storage when using SwiftPM traits.

CSR and COO can reuse a removed edge's descriptor for a later insertion. Discard
that descriptor and clear any entries keyed by it in caller-owned property maps.
An unchanged copy of the graph keeps its own edges and properties.

### IndexedOrderedEdgeStorage *(default)*

``IndexedOrderedEdgeStorage`` combines ``OrderedEdgeStorage`` with
``IndexedEdgeStorage``. Each incidence row keeps insertion order. Parallel edges
have distinct descriptors, and a loop appears once in each direction.

### OrderedEdgeStorage

Two arrays hold the edges and their endpoints in insertion order. Finding an edge takes O(1) time, or
O(log *k*) after *k* removals. Removing an edge moves the later ones forward by one place.
The uncached store scans all live edges for either incidence direction.

### CSREdgeStorage

Compressed sparse row storage groups outgoing edges by source in blocks of rows.
Each block has a flat array of edge identifiers and its own row offsets.
Inserting or removing an edge shifts only the remaining entries in its block.
An empty row is available for the next source. Removing the last edge into a
vertex releases its incoming bucket.

`edges()`, `outgoingEdges(of:)` and `incomingEdges(of:)` return copy-on-write
snapshots of the stored descriptors in O(1) average time. Iterating still takes time
proportional to the number of edges returned. Keeping a snapshot across
an edit can cause the affected set to be copied. The snapshot preserves
descriptor order, and a removed descriptor can still be reused by the store.

**Use when:**
- The graph is mostly read after construction (analytics, batch algorithms).
- You run many traversals over a static or rarely-mutated topology.
- Edge count is large and you want compact memory.

**Avoid when:** the graph mutates heavily after construction. CSR's flat layout is not append-friendly compared with the ordered backend.

### COOEdgeStorage

Coordinate storage keeps each source and destination together in a reusable slot.
Removing an edge releases both endpoints. Both incidence queries scan all allocated
slots, including vacant ones.

**Use when:** you are bulk-loading from an edge list, exporting to a tabular format, or you want a simple representation with no per-vertex index and don't need ordered incoming-edge lookups.

### BinaryEdgeStore

Per-vertex `(left, right)` child slots. With this store, the adjacency list
conforms to ``MutableBinaryIncidenceGraph``. An ordinary insertion fills the
left slot first, then the right slot and replaces the right child if both
slots are full. Use a positional write to choose the slot explicitly.

```swift
var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
let root = tree.addVertex()
let child = tree.addVertex()
tree.setRightNeighbor(of: root, to: child)
precondition(tree.leftNeighbor(of: root) == nil)
```

The adjacency list delegates positional writes to its binary store. The
built-in store supports a right child with an empty left position. If you
implement ``MutableBinaryIncidenceGraph`` directly, the default setters assume
left-first insertion and decline a right-only write. Implement positional
setters yourself for independent slots or to validate replacements before
removing a child.

**Use when:** modelling binary trees or any structure where every vertex has at most two outgoing edges with positional meaning.

## Caching incoming and outgoing edges

``IndexedEdgeStorage`` maintains an ordered set for each incidence direction. Fetching
a bucket takes O(1) expected time, and iterating it takes time proportional to
its degree. The extra memory and write cost can pay off for repeated queries
on ordered and COO storage. CSR already maintains indexes in both directions.
For a binary tree, retrieving children is constant time but finding incoming
edges scans the store.

Use the indexed store directly when you only need edge storage.

```swift
var roads = IndexedOrderedEdgeStorage<String>()
let road = roads.addEdge(from: "Depot", to: "Harbor")
precondition(roads.incomingEdges(of: "Harbor").first == road)
```

A client store can also keep its own full-edge sequence. For example, if `ArrayEdgeStore.edges()` returns `[Int]`, the cached graph still returns that array.

```swift
var graph = AdjacencyList.with(edges: ArrayEdgeStore().indexed())
let a = graph.addVertex()
let b = graph.addVertex()
graph.addEdge(from: a, to: b)
let all: [Int] = graph.edges()
precondition(Array(graph.incomingEdges(of: b)) == all)
```

The cache builds its incoming and outgoing ordered sets in the order of the base store’s `edges()`. Subsequent insertions append to the affected buckets and removals preserve the order of surviving edges. Binary stores list the left edge first. Inorder traversal reads the positions directly, even on a view that sorts the outgoing edges.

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
| General-purpose, mixed read/write         | `IndexedOrderedEdgeStorage` (default)            |
| Static graph, heavy traversal workload    | `CSREdgeStorage`  |
| Bulk loading from edge list / interchange | `COOEdgeStorage`                                  |
| Binary trees                              | `BinaryEdgeStore`                                 |

## Topics

### Related

- <doc:PluggableArchitecture>
- <doc:ChoosingGraphType>
- <doc:PropertiesAndPropertyMaps>
