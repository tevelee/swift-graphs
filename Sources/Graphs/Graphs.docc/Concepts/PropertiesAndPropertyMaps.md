# Properties and Property Maps

Learn how to associate data with vertices and edges using the property system.

## Overview

Swift Graphs separates **graph structure** (connectivity) from **graph data** (attributes). The property system allows you to attach arbitrary data to vertices and edges without modifying the graph structure itself.

## Choose the smallest tool

| What you need | Start here |
| --- | --- |
| Read a typed key directly | `streets[edge][Minutes.self]` |
| Read one field once | `streets[edge].minutes` |
| Minimize a property on an adjacency list | `weight: .property(Minutes.self)` or `weight: .property(\.minutes)` |
| Share one property across several operations | `streets.edgeMap(of: Minutes.self)` or `graph.vertexMap(of: \.population)` |
| Compute a value from a descriptor | `graph.edgeMap { … }` or `graph.vertexMap { … }` |
| Use an existing cost definition as a map | `graph.costs(cost)` |
| Read or update an existing dictionary | `distances.propertyMap` or `&distances.propertyMap` |
| Keep editable values outside the graph | `graph.makeVertexMap(default:)` or `graph.makeEdgeMap(default:)` |
| Store several typed properties per vertex or edge | `graph.makeVertexMap()` or `graph.makeEdgeMap()` |

Maps made from property keys and key paths capture the graph value at creation. Recreate them after editing a value-type graph. For a cost that already lives in a map, pass `weight: .map(fares)` directly.

## Name vertices as you add edges

An adjacency list creates its own vertex descriptors. When your data names each vertex, pass the property that stores the name. Each call creates one vertex per distinct name and returns them, so you can connect later edges to the same vertices.

```swift
enum Name: VertexProperty { static let defaultValue = "" }

extension VertexProperties {
    var name: String {
        get { self[Name.self] }
        set { self[Name.self] = newValue }
    }
}

var modules = AdjacencyList()
let vertices = modules.addEdges(providing: \.name, edges: [("App", "Core"), ("App", "UI")])
if let ui = vertices["UI"], let core = vertices["Core"] {
    modules.addEdge(from: ui, to: core)
}
```

A second call does not look up names from the first one. It creates a new vertex for every name it mentions. If the names are the identity of your vertices, use a ``KeyedGraph``.

A batch of endpoint pairs only needs writable vertex properties and the ability to add edges. You can use it with a computed edge property. Include a third element in each tuple to configure stored edge properties on a graph that supports writing them.

When the two groups are known up front, choose a partition and set the vertex properties together. This example uses the BipartiteGraph trait.

```swift
var shifts = BipartiteAdjacencyList()
let worker = shifts.addVertex(to: .left) { $0.name = "Ana" }
let shift = shifts.addVertex(to: .right) { $0.name = "Monday" }
shifts.addEdge(from: worker, to: shift)
```

## Sharing property values across actors

A property bag can hold a reference to a mutable object, such as a traversal’s
predecessor edge. Copying the bag preserves that reference. Keep the bag and
any graph that stores it on the actor that owns those objects. This includes
``AdjacencyList``, ``AdjacencyMatrix`` and ``BipartiteAdjacencyList``.

To share one property, read it on the owning actor and require the selected
value to be `Sendable`. Other properties can stay local.

```swift
import Graphs

func label<P: VertexProperty>(
    _ key: P.Type, in properties: VertexPropertyValues
) -> P.Value where P.Value: Sendable {
    properties[key]
}
```

For topology alone, use `graph.snapshot()` when the descriptors are `Sendable`.
A snapshot keeps directed incidences and leaves separate properties with the
original graph. For a route query, you can often share just the saved
`distanceMap`. See <doc:ReusingResults#Share-work-between-tasks>.

## Using your own property map

A ``PropertyMap`` reads a value by key. A ``MutablePropertyMap`` also writes values
and provides a default implementation of removal. The map chooses how to address
its keys. For example, a transit network can use each stop's array index.

The following program counts hops from stop 0. Stop 2 has a direct connection,
and stop 3 is isolated. The search uses the supplied map to track discovery, so
`Stop` needs only its index. Start with `nil` for every stop. Pass the map with
`&`, then read the distances from that same variable.

@Snippet(path: "Graphs/Snippets/DistanceMap")

With the Pathfinding trait enabled, Dijkstra can read edge weights from another
map and use the same vertex map type for tentative distances. Here the direct
connection costs 10 and the two-hop route costs 2.

```swift
struct Fares: PropertyMap {
    subscript(edge: SimpleEdge<Stop>) -> Int {
        edge.source.index == 0 && edge.destination.index == 2 ? 10 : 1
    }
}

var fares = IndexedPropertyMap(count: connections.count, repeating: Int?.none, index: \Stop.index)
routes.shortestDistances(
    from: start, storingIn: &fares, using: .dijkstra(weight: .nonnegative(.map(Fares())))
)
precondition(fares[end] == 2 && fares[isolated] == nil)
```

### Making a query into a map

Use a vertex map when a caller chooses the sources. The closure runs on each read and can call any existing graph operation. For a single origin, call that operation directly.

```swift
import Graphs

let routes = InlineGraph(edges: [(0, 1), (1, 2)])
let hops = routes.vertexMap { routes.shortestDistances(from: $0) }
let reachable = routes.vertexMap { routes.reachableVertices(from: $0) }
let eccentricity = routes.vertexMap { source in
    let row = hops[source]
    return row.count == routes.vertexCount ? row.values.max() : nil
}
precondition(hops[0][2] == 2 && reachable[1] == [1, 2])
precondition(eccentricity[0] == 2 && eccentricity[1] == nil)
```

This map returns `nil` when any vertex is unreachable. The Analysis trait’s `routes.distanceMetrics.eccentricities(using: .bfs())` records `.infinite` in that case and also gives you the radius and diameter.

Use `edgeMap` for a function of an edge descriptor, or `costs(_:)` to bind a cost definition to one graph value.

## Choose a cost by where the data lives

Dijkstra minimizes total cost. The unweighted overload counts steps. Use the same graph for either question.

For one unit per edge, `.unit` supplies `UInt(1)`. If another input fixes the numeric type, use `.uniform(1)`. For example, `pipes.flow(from: a, to: b).minimumCost(capacity: .uniform(1), unitCost: .value)` gives each pipe one unit of capacity and reads its signed price.

Choose a reader based on where the cost lives. To use a signed cost with Dijkstra when you know every value is nonnegative, wrap that reader in `.nonnegative(…)`.

| Where is the cost? | Unsigned or already validated | Signed, known to be nonnegative |
| --- | --- | --- |
| A field on the edge itself | `.edge(\.minutes)` | `.nonnegative(.edge(\.minutes))` |
| The numeric edge value in a keyed graph | `.value` | `.nonnegative(.value)` |
| A field of a keyed edge record | `.value(\.minutes)` | `.nonnegative(.value(\.minutes))` |
| An edge property key | `.property(Minutes.self)` | `.nonnegative(.property(Minutes.self))` |
| A field in an adjacency list's edge properties | `.property(\.minutes)` | `.nonnegative(.property(\.minutes))` |
| A separate map | `.map(fares)` | `.nonnegative(.map(fares))` |

In a generic function, require ``EdgePropertyGraph`` to read `.property(Minutes.self)`. The key works across property containers. A key path such as `.property(\.minutes)` also needs a `minutes` field on the graph’s `EdgeProperties` type. If the record lives in a weighted graph’s stored edge value, read it with `.value(\.minutes)`.

For example, `routes.shortestPath(from: a, to: b, weight: .edge(\.minutes))` uses Dijkstra when `minutes` is a `UInt`.
When the cost is the numeric edge value of a keyed graph, leave the reader out. `streets.shortestDistances(from: "G", using: .dijkstra())` reads `.value`.
Keep the `weight:` label on graph methods, because `shortestPath(from:to:)` without it counts steps. Field readers also accept closures.

### Choose a search for signed costs

Dijkstra and uniform-cost search require a ``NonnegativeWeight``. Unsigned costs work directly. For example, on platforms with `UInt128`, a graph storing `UInt128` can use `.dijkstra()` and keep distances wider than `UInt64.max`.

When you know every cost is zero or greater, wrap the same reader you already use. For example, `.nonnegative(.map(fares))` keeps reading the fare map. For a graph storing `Int` minutes on each edge, use `.dijkstra(weight: .nonnegative(.value))`. Both Dijkstra and uniform-cost search can start from several vertices.

The check runs only when a search reads the cost. Reading a negative cost traps, and an unread negative edge can invalidate the answer. To validate before insertion, store values created with `Nonnegative(exactly:)` and use the plain `.edge`, `.value` or `.property` reader.

If a transfer credit can make a leg cost less than zero, the built-in `fromAnyOf(_:)` searches cannot compare fares. On a graph with a repeatable vertex list and outgoing rows, run Bellman–Ford once per starting station. Check every result before comparing the fares. An interrupted search or a reachable negative cycle can invalidate the comparison.

```swift
let fares = WeightedGraph<String, Int> {
    ("West", "Park", 3)
    ("East", "Bridge", 4)
    ("Bridge", "Park", -2)
}
let rows = ["West", "East"].map { fares.shortestPaths(from: $0, using: .bellmanFord()) }
if rows.allSatisfy({ $0.status == .complete }) {
    let cheapest = rows.compactMap { $0.distance(to: "Park")?.finiteValue }.min()
    precondition(cheapest == 2)
}
```

### Route by a stored label

Each ride stores a fare class. The direct express ride costs eight. Two local rides cost four in total.
Use `.value` with a closure to look up each fare. Use `.unit` to count rides on the same network.

```swift
import Graphs

let rides = WeightedGraph<Int, String> {
    (0, 2, "express")
    (0, 1, "local")
    (1, 2, "local")
}
let fares: [String: UInt] = ["express": 8, "local": 2]
let price = rides.shortestDistance(from: 0, to: 2, using: .dijkstra(weight: .value { fares[$0, default: 8] }))
let steps = rides.shortestDistance(from: 0, to: 2, using: .dijkstra(weight: .unit))
precondition(price == 4 && steps == 1)
```

Here, eight is also the fare for an unknown fare class. If the prices are keyed by edge descriptor, pass `.map(faresByEdge, default: 8)` instead.
For a stored record with a `UInt` field, the reader is simply `.value(\.minutes)`.

## Compose fares from existing maps

A return ticket costs twice the single fare, plus one airport fee. Use a closure for a one-off calculation. Keep a map when the same rule drives several queries or another algorithm needs it.

@Snippet(path: "Graphs/Snippets/FareMaps")

`mapValues` transforms one value, `combining` reads two maps at the same key, and `pullback` lets a caller use a different key type. The transformations run on each read. For expensive inputs, `materialized(for:)` reads each distinct requested key once and returns a dictionary. Use `memoized()` instead when the keys arrive over time.

Use `stops.min(by: total)` for the cheapest stop and `stops.max(by: total)` for the most expensive. Both keep the first stop in a tie and return `nil` for an empty sequence. Like `sorted(by:)`, each reads one fare per stop in input order, including repeated stops. Finding one extreme takes a single pass and constant extra space.

Attach `observingReads` before memoization to measure cache misses. Attach it afterwards to see every read, including hits.

## Choosing storage for a map

Use ``IndexedPropertyMap`` when you can assign each key a stable slot in
`0..<count`. This works for vertex descriptors, edge descriptors, and application
types. For integer slots, `IndexedPropertyMap(count: count, repeating: value)`
uses the key itself. For other keys, pass a key path such as `index: \Stop.index` to the initializer.
For another storage layout, implement the read/write subscript of ``MutablePropertyMap``.

When keys are names or sparse identifiers, build a ``DescriptorIndex`` once
and reuse it to allocate independent maps. Grouping by the result gives a
reverse lookup from a hop count to all stops at that distance.

```swift
import Graphs

let lines = InlineGraph(edges: [("A", "B"), ("A", "C"), ("D", "C")])
let stops = lines.vertexIndex()
var hops = stops.map(repeating: Int?.none)
lines.shortestDistances(from: "A", storingIn: &hops)
let layers = lines.vertices().grouped(by: hops)
// layers[1] contains B and C. layers[nil] contains D.
```

`stops["B"]` returns an optional position and `stops.descriptors[0]` returns
the first stop. Only use a dense map with keys in its index. Rebuild the
index when the descriptors change.

To share the result with another task, read `hops.values`. The array contains
one entry per slot in `stops.descriptors` order, including `nil` for unreachable
stops. The worker can use `zip(stops.descriptors, values)` to read each stop
alongside its result. For a custom index, the array includes unused slots
and reads no keys. The index function stays on the owning task.

To reuse an indexed map for a second search, fill every slot with `nil`.
This takes one pass over the stored values and skips descriptor lookups.
A copy of the map keeps its earlier results.

```swift
import Graphs

let routes = InlineGraph(edges: [("Depot", "Park"), ("Park", "School")])
let stops = routes.vertexIndex()
var hops = stops.map(repeating: Int?.none)
routes.shortestDistances(from: "Depot", storingIn: &hops)
let values = hops.values

hops.fill(with: nil)
routes.shortestDistances(from: "Park", storingIn: &hops)
precondition(hops["Depot"] == nil && hops["School"] == 1)
precondition(values == [0, 1, 2])
```

Reading `values` takes constant time. The array shares storage until a write
requires a copy. Reference elements still refer to the same objects.
A grid vertex map exposes `values` in row-major order. Both `values` and
`fill(with:)` cover the whole grid, including cells hidden by a filtered view.

An index reuses a listing that already supports constant-time lookup. If
removals left gaps in the descriptor numbers, building the index creates
a hash table once. All maps made from the index share those positions.

For edges, `edgeIndex()` assigns one
slot per distinct descriptor in `edges()`. Repeated equal edge values
share a slot. An undirected view can list only one orientation per link,
so use `edgeIdentity(of:)` as the key in a dictionary when both directions
need to share a value. Equal inline roads also share that key. See <doc:GraphConcepts#Choose-the-edge-identity> for a comparison with keyed edges.

For hashable vertices, omit `storingIn:` to get a dictionary. To choose the storage,
create a mutable map and pass `storingIn: &map`. Read the labels from that same map.
For a fresh search, every vertex must read as `nil`. If you want to keep an
empty template, make a separate copy for each search using a map with value semantics.

If you already own a dictionary, pass its `propertyMap` by reference.
For a distance query, start with an empty dictionary so every vertex reads
as `nil`. The search writes only the stops it reaches.

```swift
import Graphs

let routes = InlineGraph(edges: [("Depot", "Park"), ("Park", "School")])
var hops: [String: Int] = [:]
routes.shortestDistances(from: "Depot", storingIn: &hops.propertyMap)
precondition(hops["School"] == 2)

// Keep the first result and reuse a separate map for later searches.
var distances = hops.propertyMap
distances.removeAll(keepingCapacity: true)
routes.shortestDistances(from: "Park", storingIn: &distances)
precondition(distances["Depot"] == nil && distances["School"] == 1)
precondition(hops["School"] == 2)
```

A ``SparsePropertyMap`` follows dictionary subscript rules. Assigning `nil`
removes an entry. When the dictionary stores optional values, assigning
`.some(nil)` keeps the key and records a nil value.

For edge costs supplied by the caller, a native dictionary can specify just the
exceptions to a common cost. Here the express link costs 9 and each local link
costs 1. The same `CostDefinition` factories work for weights, capacities, and
unit costs in algorithms that accept those inputs.

```swift
import Graphs

let transit = InlineGraph(edges: [(0, 2), (0, 1), (1, 2)])
let tariffs = [SimpleEdge(source: 0, destination: 2): 9]
let prices = transit.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.map(tariffs, default: 1))))
precondition(prices[2] == 2)
```

Outside a cost definition, wrap existing entries with
`DictionaryPropertyMap(tariffs, defaultValue: 1)` to use them with any property-map consumer.

To compare scenarios on the same graph, override individual entries of a base
map. Each lookup checks the overrides first. This example discounts one link
and uses the original rates for the rest.

```swift
let standard = DictionaryPropertyMap(tariffs, defaultValue: 1)
let express = SimpleEdge(source: 0, destination: 2)
let discounted = standard.overriding([express: 1])
let salePrices = transit.shortestDistances(from: 0, using: .dijkstra(weight: .nonnegative(.map(discounted))))
precondition(salePrices[2] == 1 && standard[express] == 9)
```

The view keeps a snapshot of the override dictionary. You can share it across
tasks when both the base map and the dictionary are `Sendable`.

You can also pass your own `PropertyMap<Key, Value?>` as the overrides, including for
non-hashable keys. An absent override reads the base value. When the base value
is itself optional, `.some(nil)` explicitly overrides it with `nil`.

For sparse storage with hashable keys, ``DictionaryPropertyMap`` stores an entry
for each key you write and returns its configured default for missing keys.
With the GridGraph trait, `grid.vertexMap(repeating:)` allocates one value per cell.

Omit `default:` to store several typed properties per descriptor. Each property
key supplies its own default. Pass a value such as `false` to store a single
flag instead.

```swift
import Graphs

enum Name: VertexProperty { static let defaultValue = "" }
enum Minutes: EdgeProperty { static let defaultValue = 5 }

let route = InlineGraph(edges: [(0, 1)])
var stations = route.makeVertexMap()
var travel = route.makeEdgeMap()
var visited = route.makeVertexMap(default: false)

stations[0][Name.self] = "Museum"
travel[SimpleEdge(source: 0, destination: 1)][Minutes.self] = 3
visited[0] = true
```

To reuse a sparse distance map across independent searches, restore its `nil`
default before each new search. Keeping capacity lets later searches reuse storage.

```swift
import Graphs

let network = InlineGraph(edges: [("depot", "junction"), ("terminal", "junction")])
var distances = DictionaryPropertyMap<String, Int?>(defaultValue: nil)
for origin in ["depot", "terminal"] {
    distances.removeAll(keepingCapacity: true)
    network.shortestDistances(from: origin, storingIn: &distances)
    precondition(distances["junction"] == 1)
}
```

To find the fewest hops from several origins to one stop, supply the origins
together. The search stops on first discovery, so the map can still have
empty entries for reachable stops. Use `fromAnyOf(sources).shortestDistances(storingIn:)`
to run a fresh search through every reachable stop.

```swift
import Graphs

let routes = InlineGraph(edges: [("depot", "park"), ("terminal", "park"), ("park", "school")])
let origins = ["depot", "terminal"]
var hops: [String: Int] = [:]
let closest = routes.fromAnyOf(origins).shortestDistance(to: "park", storingIn: &hops.propertyMap)
precondition(closest == 1 && hops["school"] == nil)

hops.removeAll(keepingCapacity: true)
routes.fromAnyOf(origins).shortestDistances(storingIn: &hops.propertyMap)
precondition(hops["terminal"] == 0 && hops["school"] == 2)
```

When several stops would work, pass a predicate. The map identifies each
discovered vertex, so the vertex type needs neither equality nor hashing.
The search records a stop before testing it and leaves later stops unread.

```swift
hops.removeAll(keepingCapacity: true)
let open = ["park", "school"]
let distance = routes.fromAnyOf(origins).shortestDistance(until: open.contains, storingIn: &hops.propertyMap)
precondition(distance == 1 && hops["park"] == 1 && hops["school"] == nil)
```

For one origin, use `routes.shortestDistance(from: "depot", until: open.contains, storingIn: &hops.propertyMap)` with a fresh map.

### Reusing a cost through a graph view

For a stored edge value, keep using `.value` through a view. An undirected view reads the same value in either direction. A field reader such as `.value(\.minutes)` works the same way.

```swift
import Graphs

let trains = WeightedGraph<String, UInt> {
    ("Center", "Airport", 45)
    ("Center", "Junction", 10)
    ("Junction", "Airport", 15)
}
let inbound = trains.filterVertices { $0 != "Junction" }.reversed()
let minutes = inbound.shortestDistance(from: "Airport", to: "Center", weight: .value)
precondition(minutes == 45)
```

Chaining `filterVertices` and `filterEdges` keeps a single filtered view over the original graph. An edge predicate only sees edges that survived earlier filters. Apply `costFromBase` once for the whole chain.

For a cost definition tied to the base graph, use `costFromBase`. For a road with a toll of 7, the return journey uses the same stored road descriptor.

```swift
import Graphs

var roads = AdjacencyList()
let a = roads.addVertex()
let b = roads.addVertex()
if let road = roads.addEdge(from: a, to: b) {
    let fare = CostDefinition<AdjacencyList, Int>.map([road: 7], default: 1)
    let walk = roads.undirected()
    let distances = walk.shortestDistances(from: b, using: .dijkstra(weight: .nonnegative(walk.costFromBase(fare))))
    precondition(distances[a] == 7)
}
```

The adapted cost reads the base of the view passed at evaluation time. A departure fee based on the stored source therefore uses the same source in either direction. For a fee based on the direction of travel, define the cost on the view and use its `source(of:)`.

### Writing a field of an existing collection

When the application already owns records, project a writable field of those
records as the algorithm's map. Continuing the `DistanceMap` example, `Stop.index` selects the station record
and `Station.hops` receives the result.

```swift
struct Station {
    var name: String
    var hops: Int?
}

var stations = ["Depot", "Junction", "Terminal", "Isolated"].map { Station(name: $0) }
stations.withPropertyMap(for: \.hops, index: \Stop.index) { hops in
    routes.shortestDistances(from: start, storingIn: &hops)
}
precondition(stations[end.index].hops == 1 && stations[isolated.index].hops == nil)
```

Omit `index:` when descriptors already are collection indices. The adapter works
with any `MutableCollection`, including slices with nonzero start indices. Pass
`\.self` as the field to use a collection of values directly. Writes made before
an error are visible in the collection when the closure throws.

For records keyed by application ID, supply a factory for missing records.
Reading a missing key uses a temporary default. Writing that key inserts a
record. An in-place edit such as `counts[id] += 1` calls the factory once
for a missing key and updates the field on that same record.

Here the first arrival creates a station. The second updates it. A later
search writes hop counts into the same catalog without changing the
arrival counts or the existing station names.

```swift
import Graphs

struct Station {
    let name: String
    var arrivals = 0
    var hops: Int?
}

let network = InlineGraph(edges: [("depot", "junction"), ("junction", "terminal")])
var catalog = ["junction": Station(name: "Main junction")]
var created: [String] = []
catalog.withPropertyMap(for: \.arrivals, default: { id in
    created.append(id)
    return Station(name: id)
}) { counts in
    counts["terminal"] += 1
    counts["terminal"] += 1
}
precondition(created == ["terminal"])

catalog.withPropertyMap(for: \.hops, default: { Station(name: $0) }) { hops in
    network.shortestDistances(from: "depot", storingIn: &hops)
}
precondition(catalog["depot"]?.hops == 0)
precondition(catalog["junction"]?.name == "Main junction")
precondition(catalog["terminal"]?.arrivals == 2 && catalog["terminal"]?.hops == 2)
```

If your records already live in a `MutablePropertyMap`, use
`records.withPropertyMap(for: \.hops) { ... }`. The underlying map supplies the
records and defines how to address them. An in-place edit reads one record
and writes it back with the updated field.

### Passing results to another algorithm

A custom algorithm can accept a `PropertyMap` when it needs keyed reads. If
callers also use native dictionaries, a lookup closure accepts either storage
type. Given nonnegative edge costs and distances to a goal, this function
returns every outgoing edge whose cost equals the decrease in distance.

```swift
import Graphs

func cheapestSteps<G: IncidenceGraph, Cost: Comparable & AdditiveArithmetic>(
    from vertex: G.VertexDescriptor, in graph: G,
    distanceToGoal: (G.VertexDescriptor) -> Cost?,
    cost: (G.EdgeDescriptor) -> Cost
) -> [G.EdgeDescriptor] {
    guard let remaining = distanceToGoal(vertex) else { return [] }
    return graph.outgoingEdges(of: vertex).filter { edge in
        guard let next = graph.destination(of: edge),
              let afterStep = distanceToGoal(next), afterStep <= remaining else { return false }
        return remaining - afterStep == cost(edge)
    }
}

// Each connection in this network is two-way.
let neighbors = [[1, 2, 4], [0, 3], [0, 3], [1, 2], [0]]
let lanes = LazyIncidenceGraph { (vertex: Int) in neighbors[vertex] }
var toGoal = IndexedPropertyMap(count: neighbors.count, repeating: Int?.none)
lanes.shortestDistances(from: 3, storingIn: &toGoal)
let choices = cheapestSteps(from: 0, in: lanes, distanceToGoal: { toGoal[$0] }, cost: { _ in 1 })
precondition(choices.map(\.destination).sorted() == [1, 2])
```

Omitting `storingIn:` in this example produces a dictionary. The same
`cheapestSteps` call then reads its distances directly.

### Caching repeated reads

See <doc:ReusingResults> for a runnable example of caching paths by origin and destination.

Use `map.memoized()` for a stable, expensive property map with hashable keys. Use `map.memoized(capacity: 32)` to keep the 32 most recently used keys. A cached optional nil counts as a value. Call `invalidate(key)` to discard one entry or `invalidate()` to clear the whole map. Applying `overriding` after memoization lets several scenarios share base values. Applying it first caches the selected scenario.

For a map whose value is a single-source result, each entry can retain a full predecessor tree. Cache hits skip the computation and its algorithm events. Keep each shared cache on one execution context. Call `invalidate()` after changes to shared inputs and rebuild maps that captured an older graph value. Clearing an input cache does not invalidate derived results.

### Filling a fresh map in one expression

Use ``MutablePropertyMap/updating(_:)`` when a stored property or a function
needs the filled map. The search determines the value type of `nil`.

```swift
let routes = InlineGraph(edges: [(0, 1), (1, 2)])
let hops = routes.makeVertexMap(default: nil).updating {
    routes.shortestDistances(from: 0, storingIn: &$0, using: .bfs())
}
precondition(hops[2] == 2)
```

A bounded search can leave a partial map. If you need a complete result,
check the search's Boolean return value inside the closure and throw on
early termination. Writes to shared storage remain visible if you throw.
To reuse storage across searches, pass a mutable map directly to
`storingIn:` with `&`.

### Tabulating values in dependency order

On an acyclic network, the number of paths from a vertex to an outlet is the sum of the
counts at its successors. DFS postorder visits those successors first. Each lookup in
the recurrence reads an earlier result or a seed value from the map.

```swift
import Graphs

let network = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
let start = 0
let outlet = 2
let downstreamFirst = network.search(from: start, using: .dfs(order: .postorder))
let paths = DictionaryPropertyMap(defaultValue: 0).tabulating(downstreamFirst) { vertex, pathsFrom in
    vertex == outlet ? 1 : network.successors(of: vertex).reduce(0) { $0 + pathsFrom($1) }
}
precondition(paths[start] == 2)
```

Choose the order and storage independently. For a grid, `grid.vertexMap(repeating:)` stores
the same recurrence in a dense array. Tabulation follows the order supplied by the caller.

To keep the seed table for another run, use a map with value semantics such as
``DictionaryPropertyMap``. Calling `tabulating(_:_:)` on a class instance updates that
same instance. A struct that shares a mutable buffer can also expose those writes
through the original map. If a step throws, earlier writes to shared storage remain visible.

Use `tabulate(_:_:)` to update an existing map in place. For example, a scheduler
can pass just the affected jobs in dependency order. Each lookup sees the latest
finish time, including those of jobs outside the update. If evaluation throws,
earlier updates remain available.

```swift
import Graphs

let duration = [2, 5, 1]
let dependencies = [[], [0], [0, 1]]
var finishTimes = DictionaryPropertyMap([0: 2], defaultValue: 0)
let affectedJobsInOrder = [1, 2]
finishTimes.tabulate(affectedJobsInOrder) { job, finishOf in
    duration[job] + (dependencies[job].map(finishOf).max() ?? 0)
}
precondition(finishTimes[2] == 8)
```

## Custom Properties

### Defining Custom Properties (Recommended)

Define one key for each piece of data. A vertex without an explicit value
returns the key's default. Add an accessor on `VertexPropertyValues` to use
dot syntax and key paths. Both spellings read and write the same property.

```swift
import Graphs

enum Population: VertexProperty {
    static let defaultValue = 0
}

extension VertexPropertyValues {
    var population: Int {
        get { self[Population.self] }
        set { self[Population.self] = newValue }
    }
}

var graph = AdjacencyList()
let city = graph.addVertex()
precondition(graph[city].population == 0)
graph[city].population = 883_305
precondition(graph[city][Population.self] == 883_305)
```

### Edge Properties

Pass a key directly to read a property. For example, `graph.vertexMap(of: Population.self)`
maps each city to its population. For edges, `.property(Minutes.self)` tells Dijkstra
which value to minimize. The path then supplies the edges in travel order for
`streets.edgeMap(of: Name.self)`.

Run `swift run EdgeMinutes` with the default traits. The fastest route follows Oak Lane and Park Walk. The last street uses the one-minute default, so the walk takes four minutes.

@Snippet(path: "Graphs/Snippets/EdgeMinutes")

If you also define a computed property for dot syntax, both readers use the same
storage. For example, a `minutes` getter that reads `self[Minutes.self]` lets you
write `.property(\.minutes)` as well.

### Plan a route while editing the street map

Keep the editable graph on its owning actor. To calculate a route in another
task, copy just the stop names and travel times into a ``KeyedGraph``. Run
`swift run ShareRoutes` with the default traits.

@Snippet(path: "Graphs/Snippets/ShareRoutes")

The copy uses the same vertex keys, so the planner can start at `home` and
finish at `school`. It assigns new edge descriptors. Both computations finish
before the task starts. The planner sees “Park” even if the name changes
before it reads that stop.

The keys, names and times are all `Sendable`. Selecting a class instance
would keep the same reference. If the task needs just one field of a local
object, read that field when building the copy.

### Generate field accessors

For a field that needs only dot syntax and key paths, the optional [GraphFields package](https://github.com/tevelee/swift-graphs/tree/main/Macros) can generate the key and accessors. Add the separate `Macros` package from a local checkout and depend on `GraphFields` alongside `Graphs` with Swift 6.0 or later.

```swift
import Graphs
import GraphFields

extension EdgePropertyValues {
    @EdgeField var minutes: UInt = 1
}

extension VertexPropertyValues {
    @VertexField var city: String = ""
}
```

Use these declarations in place of manual accessors. Keep explicit property types when serialization needs to name the keys.

### Storing application records

An external map can hold a whole application record as its value, such as a
`DictionaryPropertyMap<AdjacencyList.VertexDescriptor, City?>` with a default of
`nil`. To store properties inside ``StorageBackedAdjacencyList``, use vertex and
edge maps whose values are ``VertexPropertyValues`` and ``EdgePropertyValues``
respectively. Define keys for the fields you want to access through the graph.

## Computed Properties

Use a computed property when the graph already has enough information to
answer a query. For example, a station’s degree counts its incoming and outgoing links.
The view evaluates the closure when you read the property.

```swift
import Graphs

enum Degree: VertexProperty {
    static let defaultValue = 0
}

var graph = AdjacencyList()
let vertex = graph.addVertex()
let neighbor = graph.addVertex()
graph.addEdge(from: vertex, to: neighbor)

let graphWithDegree = graph.withVertexProperty(for: Degree.self) { vertex, graph in
    graph.degree(of: vertex)
}

precondition(graphWithDegree[vertex][Degree.self] == 1)
```

You can edit the graph through either computed property view. For example, a binary graph still supports `setRightNeighbor(of:to:)`, and a bipartite graph still supports `addVertex(to:)` and `move(vertex:to:)` when the base graph provides those operations. Read the property from the updated graph to see the effect of an edit.

A copy of the properties still computes the value each time you read it.
Assigning a value to that key on the copy overrides the computation there.
The graph continues to compute the property on demand.

```swift
var local = graphWithDegree[vertex]
local[Degree.self] = 0
print(local[Degree.self])                  // 0
print(graphWithDegree[vertex][Degree.self]) // The degree in the graph
```

Pass the key to `withEdgeProperty(for:_:)` in the same way. For example, two keys for minutes and fares can both hold integers. The key tells the graph which one to compute.
For expensive graph-wide measures such as PageRank, compute the scores once
and look them up in a map. See <doc:PropertiesAndPropertyMaps#Ranking-articles-for-a-particular-audience>.

## Property Access Patterns

Use `vertices(satisfying:)` to select vertices by their properties. The
predicate receives the property values. The sequence yields descriptors
that you can use in other graph operations.

```swift
import Graphs

enum IsCapital: VertexProperty {
    static let defaultValue = false
}

var cities = AdjacencyList()
let capital = cities.addVertex()
_ = cities.addVertex()
cities[capital][IsCapital.self] = true

// Capture the selection before changing the property used by the predicate.
let selected = Array(cities.vertices { $0[IsCapital.self] })
precondition(selected == [capital])

for city in selected {
    cities[city][IsCapital.self] = false
}
precondition(Array(cities.vertices { $0[IsCapital.self] }).isEmpty)
```

## Advanced Patterns

### Multiple Property Sets

Separate maps can share descriptors. Two renderings of the same network
can use different labels without changing the graph or each other's labels.

```swift
import Graphs

let network = InlineGraph(edges: [("A", "B"), ("B", "C")])
let labels = DictionaryPropertyMap(["A": "Airport", "B": "Bridge", "C": "Center"], defaultValue: "")
let compact = labels.overriding(["A": "AIR"])
let route = network.shortestPath(from: "A", to: "C", using: .bfs())
precondition(route?.vertices.map { labels[$0] } == ["Airport", "Bridge", "Center"])
precondition(route?.vertices.map { compact[$0] } == ["AIR", "Bridge", "Center"])
```

### Lazy Property Initialization

A vertex map computes its value on demand. Call `memoized()` to reuse it
across queries. Here two destinations share one search from the depot.

```swift
import Graphs

let routes = InlineGraph(edges: [("Depot", "Park"), ("Park", "School")])
let hops = routes.vertexMap { routes.shortestDistances(from: $0) }.memoized()
precondition(hops["Depot"]["Park"] == 1)
precondition(hops["Depot"]["School"] == 2)
```

Each cached origin retains a distance map. Use `memoized(capacity:)` to
limit the number of origins. See <doc:PropertiesAndPropertyMaps#Caching-repeated-reads>
for the lifetime of a cached result.

## Property Maps for Algorithms

Algorithms can write directly into application-owned storage. Pass a mutable map with
`&`, then read the result through the same map or its backing records.

### Labeling weakly connected components

On a warehouse floor, a one-way connection still places its endpoints in the same
region. Every vertex receives a label, including isolated vertices.

```swift
import Graphs

let floor = GridGraph(width: 4, height: 3, allowedDirections: [.down])
var zones = floor.vertexMap(repeating: Int?.none)
let zoneCount = floor.components.weak(storingLabelsIn: &zones) // 4
let sameZone = zones[.init(x: 0, y: 0)] == zones[.init(x: 0, y: 2)] // true
```

A helper that receives a component query can label any graph that lists
vertices and outgoing edges. The caller chooses the query, so the helper
doesn’t need to know how the graph finds incoming neighbors or whether it
can hash the vertices.

```swift
import Graphs

func assignZones<G: IncidenceGraph & VertexListGraph>(
    _ query: ComponentQueries<G>,
    into zones: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
) -> Int {
    query.weak(storingLabelsIn: &zones)
}

let routes = InlineGraph(edges: [(1, 0), (1, 2), (3, 3)])
var zones = IndexedPropertyMap(count: 4, repeating: Int?.none)
let count = assignZones(routes.components, into: &zones) // 2
```

When you select `components` with both directions and a vertex list available,
the search uses your map to track visits. When only outgoing rows and hashable
vertices are known, union-find writes the final labels after grouping the vertices.
Selecting the query reads no graph data.

### Reading the final flow through a pipe

A capacity map supplies the input. A separate writable edge map receives each pipe’s
final flow, including zero on unused pipes. Parallel pipes keep their own edge descriptors.

```swift
import Graphs

var pipes = AdjacencyList()
let pump = pipes.addVertex()
let tank = pipes.addVertex()
guard let main = pipes.addEdge(from: pump, to: tank),
      let backupPipe = pipes.addEdge(from: pump, to: tank) else {
    preconditionFailure("Expected two parallel pipes")
}
let capacities = DictionaryPropertyMap([main: 5, backupPipe: 2], defaultValue: 0)
var loads = DictionaryPropertyMap<AdjacencyList.EdgeDescriptor, Int>(defaultValue: 0)
let total = pipes.flow(from: pump, to: tank).maximum(capacity: .map(capacities), storingEdgeFlowsIn: &loads
)
let backupLoad = loads[backupPipe]
precondition(total == 7 && loads[main] == 5 && backupLoad == 2)
```

### Assigning colors to existing records

An exam scheduler can expose its optional slot field as a color map. Every edge makes
its endpoints conflict. A self-loop makes `plan.isProper` false.

```swift
import Graphs

struct Exam { var slot: Int? }
let conflicts = InlineGraph(edges: [("Math", "Physics"), ("Physics", "Chemistry")])
var exams: [String: Exam] = [:]
let makeExam: (String) -> Exam = { _ in Exam() }
let plan = exams.withPropertyMap(for: \.slot, default: makeExam) { slots in
    conflicts.coloring(storingIn: &slots)
}
let mathSlot = exams["Math"]?.slot
```

Inside `withTaskCancellation`, greedy and sequential coloring discard a slot if
reading it cancels the task. Earlier assignments remain in the map. Use the
schedule only after the cancellation scope succeeds.

A saved `GraphColoring` is a read-only property map. To print a timetable in registration order within each slot, group the exam names by their assigned color. Uncolored exams and names outside the graph share the `nil` group.

```swift
let schedule = conflicts.coloring()
let bySlot = ["Chemistry", "Math", "Physics"].grouped(by: schedule)
let physicsSlot = bySlot[schedule["Physics"]]
```

To find exams still waiting for a slot, group the vertices saved with the
coloring. This works even if you have already consumed the graph's vertex list.

```swift
import Graphs

let schedule = GraphColoring(
    vertexColors: ["Math": "AM", "Physics": "PM", "History": "AM"],
    vertices: ["Art", "History", "Math", "Music", "Physics"],
    isProper: false
)
let bySlot = schedule.orderedVertices.grouped(by: schedule)
let waiting = bySlot[nil] ?? []  // ["Art", "Music"]
let morning = bySlot["AM"] ?? []  // ["History", "Math"]
```

Supply the complete order when saving a partial timetable. The assignments
alone cannot tell you which exams still need a slot.

### Looking up both partners in a matching

A saved ``MatchingResult`` or ``GeneralMatchingResult`` is a read-only partner map.
For a bipartite graph of workers and shifts, use the same result to look up
the worker for a shift and to list assignments in roster order.

```swift
let matching = eligibility.maximumMatching()
let assignedWorker = matching[shift]
let shiftsInRosterOrder = workers.map(matching)
let filledShifts = workers.compactMap(matching)
```

An unmatched worker and a worker outside the graph both return `nil`.
Use `map` for one entry per worker or `compactMap` to list only assigned shifts.
Use `matching.isUnmatched(worker)` to check whether the worker was in the
graph and left without a shift.

To write partners into your own storage, pass a mutable map instead.

```swift
typealias Participant = BipartiteAdjacencyList.VertexDescriptor
var partners = DictionaryPropertyMap<Participant, Participant?>(defaultValue: nil)
let filled = eligibility.maximumMatching(storingPartnersIn: &partners)
let assignedShift = partners[worker]
```

Hopcroft–Karp uses the map while finding and replacing pairs. Inside
`withTaskCancellation`, cancellation can interrupt a pair of writes.
Read the partners only after the cancellation scope succeeds.

### Ranking articles for a particular audience

A read-only map supplies readership weights for random jumps and dead ends. The
weights must be finite and nonnegative, with a positive total on a nonempty graph.
A writable map receives the raw probabilities. Both maps are independently optional.

```swift
import Graphs

let articles = InlineGraph(edges: [("Hardware", "Index"), ("Billing", "Index")])
let readership = DictionaryPropertyMap(["Hardware": 4.0, "Billing": 1.0], defaultValue: 0)
var scores = DictionaryPropertyMap<String, Double>(defaultValue: 0)
let status = try articles.centrality(storingIn: &scores, using: .pageRank(personalization: readership))
let billingRank = scores["Billing"]

let uniform = articles.centrality(using: .pageRank())
let personalized = try articles.centrality(using: .pageRank().personalized(by: readership))
```

Both PageRank spellings read the same map. To tighten the tolerance for a particular audience, use `.pageRank().personalized(by: readership).converging(to: 1e-8)`. The map-writing call returns `status.iterations` and `status.converged`. Invalid weights throw `PageRankError.invalidPersonalization` before any scores are written.

Inside `withTaskCancellation`, PageRank leaves the score map untouched if cancellation occurs while reading weights, indexing links or computing ranks. Cancellation during the final writes leaves the entries already written in place. Use the scores after the cancellation scope returns successfully.

A saved `CentralityResult` is also a read-only property map. To favor pages with more outgoing links when restarting, pass degree scores directly to PageRank. A page with no outgoing links receives zero restart weight and can still receive visits through incoming links.

```swift
let links = InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C")])
let degree = links.centrality(using: .degree().unnormalized())
let rank = try links.centrality(using: .pageRank().personalized(by: degree))
precondition(degree["A"] == 2 && rank["C"] > 0)
```

The subscript reads the score from `values` and returns zero for an unknown vertex. Use `values[vertex]` if you need to distinguish a missing vertex from a recorded zero. Check `isComplete` before reusing scores from an interruptible computation.

When implementing `PageRankAlgorithm`, write each vertex’s score in `centrality(in:storingIn:observation:)` and return a `PageRankConvergence` report. The default `centrality(in:observation:)` collects those writes into a `CentralityResult` in one run. It keeps the last score for each vertex and breaks ties by first write, so write in graph order to preserve that order. A strategy that already holds the scores in graph order can supply its own result directly.

### Weight links separately from vertices

Readership determines where a reader restarts. A link’s click count determines which link the reader follows when leaving a page. Use `weighted(by:)` with a `CostDefinition` returning a finite nonnegative `Double`. Invalid link strengths violate a precondition. A page with no positive outgoing link restarts.

```swift
let links = InlineGraph(edges: [("Index", "Hardware"), ("Index", "Billing")])
let rank = try links.centrality(
    using: .pageRank()
        .personalized(by: readership)
        .weighted(by: .edge { $0.destination == "Hardware" ? 3.0 : 1.0 })
)
```

On graphs that list vertices and outgoing edges, the same strength definition works with `.eigenvector().weighted(by:)` and `.louvain().weighted(by:)`. Each parallel link contributes independently. Omitting the modifier gives each link unit strength.

### Derive fares from group membership

A `VertexPartition` is a read-only property map from vertices to optional group indices. Use a saved result’s `partition` or assign the groups yourself. For example, a journey costs one unit per leg inside a known zone and four units per leg across zones or through an unassigned stop.

```swift
let routes = InlineGraph(edges: [
    ("Home", "East"), ("East", "Work"),
    ("Home", "Park"), ("Park", "West"), ("West", "Work")
])
let zones = VertexPartition(groups: [["Home", "Park", "West", "Work"], ["East"]])
let starts = zones.pullback(\SimpleEdge<String>.source)
let ends = zones.pullback(\SimpleEdge<String>.destination)
let fares = starts.combining(ends) { a, b in a != nil && a == b ? 1 : 4 }
let cost = routes.shortestDistance(
    from: "Home", to: "Work", using: .dijkstra(weight: .nonnegative(.map(fares)))
)
precondition(cost == 3)
```

The three legs through Park and West cost three units. The two legs through East cost eight. The maps read both endpoints from the same partition on demand.

### Aggregate links between groups

A quotient normally keeps every crossing edge. When a visualization only needs the total traffic between two groups, accumulate it as you build the quotient. Use a partition you already know or one from `network.communities().partition`. Supply a fresh value type as the initial accumulator. Read the original edge’s data through its descriptor.

```swift
import Graphs

let network = InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C")])
let messages = DictionaryPropertyMap([SimpleEdge(source: "A", destination: "C"): 4.0], defaultValue: 1.0)
let groups = VertexPartition(groups: [["A", "B"], ["C"]])
let traffic = network.quotient(by: groups, initialEdgeValue: 0.0) { total, edge in
    total += messages[edge]
}
precondition(traffic.edges().map { traffic[$0] } == [5.0])
```

Read an aggregated edge’s value with `traffic[edge]`. For a partition into strongly connected components, `components.condensation(in:initialEdgeValue:accumulate:)` accepts the same reduction.

### Reading saved labels

If you already computed `shortestPaths(from:using:)`, use `result.path(to: goal, in: graph)` for a route. To consume the labels individually, read `result.distanceMap[goal]` and `result.predecessorMap[goal]`. The ordinary search saves one incoming edge for a reached destination. With `recordingAllPredecessors()`, the same lookup returns every optimal incoming edge in discovery order, including parallel services.

```swift
let routes = graph.shortestPaths(from: start, using: .bfs().recordingAllPredecessors())
let hops = routes.distanceMap[goal]
let finalLegs = routes.predecessorMap[goal] ?? []
```

A completed search reports `.infinite` for a listed unreachable vertex. If the search stops before it can establish every tie, both maps are empty. See <doc:ReusingResults>.

## Performance Considerations

A `DictionaryPropertyMap` stores only the keys you write. Reading a missing
key returns the default without allocating an entry. Use an indexed map
when keys have dense indices and you expect to visit most of them.

A computed property runs its closure on every read. If you need the same
value several times during a step, keep it in a local variable. To keep
results across steps, choose between materializing a known set of keys
and memoizing queries as they arrive.

## Common Patterns

### Temporary Algorithm State

A local map keeps search results separate from the graph. Use the graph's
vertex descriptor as the key. An absent distance distinguishes an unreachable
vertex from the origin, whose distance is zero.

```swift
import Graphs

var graph = AdjacencyList()
let start = graph.addVertex()
let stop = graph.addVertex()
let isolated = graph.addVertex()
graph.addEdge(from: start, to: stop)

var hops = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: nil)
graph.shortestDistances(from: start, storingIn: &hops)
precondition(hops[start] == 0 && hops[stop] == 1 && hops[isolated] == nil)
```

### Saving Properties

With the Serialization trait, `GraphFormatter` writes a graph as JSON, GraphML
or DOT. Pass the same keys when writing and reading. Look up the restored
values using descriptors from the new graph.

```swift
import Graphs

enum Name: VertexProperty { static let defaultValue = "" }
enum Minutes: EdgeProperty { static let defaultValue = 0 }

var graph = AdjacencyList()
let start = graph.addVertex()
let end = graph.addVertex()
graph[start][Name.self] = "Depot"
graph[end][Name.self] = "Park"
if let edge = graph.addEdge(from: start, to: end) {
    graph[edge][Minutes.self] = 8
}

let formatter = GraphFormatter()
let text = try formatter.string(
    from: graph, using: .json(),
    vertexProperties: [Name.self], edgeProperties: [Minutes.self]
)

var copy = AdjacencyList()
try formatter.read(
    text, using: .json(), into: &copy,
    vertexProperties: [Name.self], edgeProperties: [Minutes.self]
)
precondition(Set(copy.vertices().map { copy[$0][Name.self] }) == ["Depot", "Park"])
precondition(copy.edges().map { copy[$0][Minutes.self] } == [8])
```

- Only listed properties are saved. One that is missing from a file keeps its default value.
- JSON, DOT and GraphML readers leave property storage untouched for a vertex or edge with no matching fields. When several fields match, the reader writes the updated properties together. A default declared in the file counts as a value.
- JSON and GraphML check vertex IDs and edge endpoints before adding anything. If a requested property fails to decode, the JSON, GraphML and DOT readers remove the vertices and edges added by that read. The graph may still advance its descriptor counters.
- The reading graph creates its own descriptors. Store an identifier as a property if you need to find a vertex again.
- A property is saved under its type name. Conform it to ``SerializableProperty`` to declare another `name`, which also keeps files readable after you rename the type.
- When writing JSON or DOT, use distinct names within the vertex list and within the edge list. A vertex property and an edge property can share a name. Both readers and writers select each property type once per list and ignore types that do not apply. When reading, two different property types can use the same name to load the same field.
- GraphML and DOT store text. They restore strings, numbers, Booleans and other types that can be created from their description. JSON also restores `Codable` types.
- GraphML and DOT leave out optional properties without a value.
- GraphML matches node and edge keys separately. You can pass the same list to `vertexProperties` and `edgeProperties`. Each list contributes only the properties that apply to that kind of element. If several keys share a name, pass all the matching properties in the order the file declares those keys, or omit that name. Asking for only some of them throws before any vertices are added.
- The DOT reader follows the Graphviz grammar, so it also reads files from other tools. An edge to a subgraph reaches every vertex in it, and text that does not follow the grammar throws an error that names the line.
- Use `.dot()` to keep parallel edges. With `.dot(strict: true)`, writing throws if the file would combine two edges. In a strict undirected file, `A -- B` and `B -- A` describe one edge. When reading a strict file, repeated statements update that edge’s attributes.
- An undirected DOT or GraphML file gives each edge once, from the first vertex it names to the second. Use `undirected()` on the graph that you read to follow its edges both ways. When you save an undirected graph, pass `directed: false` to `.dot()` or `.graphML()`.

### Saving Keys and Stored Values

A ``KeyedGraph`` keeps its values itself, and so does a ``WeightedGraph``. Every format saves them without a property list, and reading restores them under the same keys:

```swift
import Graphs

let routes = WeightedGraph<String, UInt> { ("SF", "LA", 380) }
let text = try GraphFormatter().string(from: routes, using: .json())

var restored = WeightedGraph<String, UInt>()
try GraphFormatter().read(text, using: .json(), into: &restored)
let miles = restored.edges().map { restored[$0] }  // [380]
precondition(miles == [380])
```

- JSON stores each value as `value` beside the endpoints. DOT uses an attribute named `value`, and GraphML a key named `value`. Both formats reserve that name where the graph stores a value. For example, a weighted graph can use `value` for a vertex property. Choose another name for an edge property, such as `travelTime`.
- A value of type `NoValue` is left out. A missing value is `nil` for an optional type. For any other type it throws an error that names the vertex or edge.
- JSON needs values that are `Encodable` and throws for others, such as an infinite `Double`. DOT and GraphML write the description of a value, so use JSON to restore structured values.
- Keys are created from the identifiers in the file. `String` and `Int` work. Make your own key type ``SerializableDescriptor`` to save it and `LosslessStringConvertible` to read it, with a `description` that equals its `serializedIdentifier`.
- Reading into a graph with contents adds to them. A vertex that is already there keeps its edges and takes the value in the file. If reading throws, the graph is unchanged.
- Filtering a keyed graph saves the values of the visible vertices and edges. Reversing it keeps those values and swaps the endpoints of each edge.

### Style a DOT export

Use the original descriptors to look up a label or highlight the edges of a route. The closures return attribute names and plain string values. The DOT writer quotes and escapes the values for you.

```swift
import Graphs

let graph = WeightedGraph<String, UInt> {
    ("A", "B", 2)
    ("B", "C", 3)
    ("A", "C", 8)
}
let names = DictionaryPropertyMap(["A": "Airport", "B": "Bridge", "C": "Center"], defaultValue: "")
let route = graph.shortestPath(from: "A", to: "C", using: .dijkstra())
let highlighted = Set(route?.edges ?? [])
let text = try GraphFormatter().string(
    from: graph,
    using: .dot()
        .nodeAttributes { vertex in ["label": names[vertex]] }
        .edgeAttributes { edge in highlighted.contains(edge) ? ["color": "red"] : [:] }
)
precondition(text.contains("Airport") && text.contains("red"))
```

Returning an empty dictionary leaves existing attributes alone. Per-item attributes override the file defaults and matching serialized property names. When several closures supply the same key, the last one wins. Use distinct names for styling and data you need to read back.

DOT reserves `value` on nodes when the graph stores vertex values and on edges when it stores edge values. The writer throws if a default or a styling closure supplies that attribute in the reserved domain. For example, use `["label": String(routes[edge])]` to display a route’s weight. This keeps the stored weight available for reading back.

### Property Validation

```swift
import Graphs

enum Population: VertexProperty {
    static let defaultValue = 0
}

extension VertexPropertyValues {
    var population: Int {
        get { self[Population.self] }
        set {
            precondition(newValue >= 0, "Population must be non-negative")
            self[Population.self] = newValue
        }
    }
}
```

## Next Steps

- Choose the capabilities your graph needs in <doc:GraphConcepts>.
- See how algorithms accept property maps in <doc:PluggableArchitecture>.

## See Also

- <doc:GraphConcepts>
- <doc:PluggableArchitecture>
- <doc:ChoosingGraphType>
- ``PropertyGraph``
- ``PropertyMap``
