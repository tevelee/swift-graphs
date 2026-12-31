# Verifying results

Check a saved answer against a finite graph without running its solver again.

## Check a saved route after a closure

After the direct road closes, a detour still connects the same towns. Check the original trip before displaying it again.

```swift
import Graphs

var roads = InlineGraph(edges: [("A", "B"), ("B", "C"), ("A", "C")])
let direct = roads.edges().first { $0.destination == "C" && $0.source == "A" }!
let trip = GraphPath(from: "A", edges: [direct], in: roads)!
try trip.verify(in: roads)

roads.remove(edge: direct)
do {
    try trip.verify(in: roads)
} catch VerificationError.invalidPath {
    print("Find a new route")  // A to C is still reachable via B.
}
```

A path records the specific edge for each step. A different parallel road cannot stand in for the one you chose. With inline edges, include an identifier in the edge value to distinguish lanes that share endpoints. Equal descriptors with the same endpoints are indistinguishable, even if a storage slot has been reused.

The check accepts repeated steps and requires every vertex to be listed, including the starting vertex of a trip with no edges. It checks whether you can still follow the route. If travel times changed, run a new search to find the fastest route.

On a storage-backed adjacency list, verification checks the saved edge descriptors directly. Reversing the graph, computing properties, assigning a bipartition or opting into task cancellation keeps this shortcut. A filter can hide a live edge, so verification checks the filtered rows.

A short route on an adjacency list can reuse the vertex index. If the vertex listing is a `UniqueElements` collection backed by a hash table or consecutive descriptor numbers, the verifier checks just the vertices on the path. Gaps in the numbers can make individual lookups more expensive. In that case the verifier checks the listing once.

For a delivery route that returns to the depot, verification opens the depot's outgoing row at most once. With hashable edge descriptors, it looks up each outgoing road among the required departures. One live road can justify several trips to the same stop. Edges that support only equality also work, but each road may need a comparison with every remaining departure.

## Check the claim a result makes

A successful topological sort must contain every vertex exactly once and put every prerequisite first. When a cycle prevents a complete order, the cycle itself proves that no such order exists.

```swift
let dependencies = InlineGraph(edges: [("Core", "UI"), ("UI", "Core"), ("UI", "App")])
let result = dependencies.topologicalSort(using: .kahn())
try result.verify(in: dependencies)

if result.hasCycle {
    let affected = dependencies.reachableVertices(fromAnyOf: result.cycleVertices)
    print(affected.sorted())  // ["App", "Core", "UI"]
}
```

This checks one directed cycle, with an implicit edge from the last vertex to the first. Another independent cycle may block tasks outside that reachable set. A cyclic result provides no guarantee about the order of its other vertices.

For a bipartition, direction is irrelevant. Every edge requires different sides for its endpoints. A triangle violates that rule even when all its edges point forward.

```swift
let triangle = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
try triangle.verifyOddCycle([0, 1, 2])

let path = InlineGraph(edges: [(0, 1), (2, 1)])
try path.verifyBipartition(left: [0, 2], right: [1])
```

List each cycle vertex once. A single vertex proves an odd cycle only when it has a self-loop. A bipartition must include isolated vertices too.

Cycle verification checks that every vertex is listed before opening any outgoing rows. A directed cycle needs an edge to the next vertex in each row. An odd cycle accepts either direction. In the triangle above, the rows for 0 and 1 already prove all three steps, so the verifier skips the row for 2. Each row is opened at most once.

On an adjacency list with unindexed ordered or COO edge storage, asking for one outgoing row scans the entire store. To check a bipartition, topological order or cycle, the verifier reads the stored endpoints in a single pass. It skips removed edges and stops once it has found every step of a cycle.

## Explain a shortage

You can check a saved matching or flow in Core. Enable the Optimization trait to compute one with `jobs.maximumMatching()` or `network.maximumFlow(from:to:capacity:)`.

Verifying a bipartite matching with hashable edge descriptors returns a minimum vertex cover. Every eligible pair touches the cover. Since matched pairs have disjoint endpoints, the cover bounds the number of pairs from above. A matching of the same size attains that bound.

```swift
import Graphs

let shifts = InlineGraph(edges: [("Ada", "Mon"), ("Bea", "Mon"), ("Cy", "Tue")])
let slots: Set<String> = ["Mon", "Tue"]
let selected = shifts.edges().filter { $0.source == "Ada" || $0.source == "Cy" }
if let jobs = shifts.bipartiteView(partition: { slots.contains($0) ? .right : .left }),
    let matching = MatchingResult(matchingEdges: selected, in: jobs)
{
    let cover = try matching.verify(in: jobs)
    let people = Set(jobs.leftPartition()).subtracting(cover)
    let choices = Set(jobs.rightPartition()).intersection(cover)
    print(people.sorted(), choices.sorted())  // ["Ada", "Bea"] ["Mon"]
}
```

Ada and Bea share one slot. Either person could fill it, but one must go without. The same calculation works with the sides exchanged. Verification checks the maximum number of pairs. A weighted assignment has a separate cost objective.

## Check a flow against its cut

A feasible flow and a separating cut with the same capacity prove optimality. Supply the original capacities so the verifier can sum the crossing edges independently.

Here two parallel edges can carry a total of six units to vertex 1. Only three units can reach vertex 2. A saved flow that sends three units leaves three units of capacity on the first leg and none on the second.

```swift
import Graphs

let network = InlineGraph(edges: [(0, 1), (0, 1), (1, 2)])
let first = network.edges()[0]
let last = network.edges()[2]
let flow = MaximumFlowResult(
    flowValue: 3,
    edgeFlows: [first: 3, last: 3],
    residualCapacities: [first: 3, last: 0],
    cutEdges: [last],
    sourceSideVertices: [0, 1],
    sinkSideVertices: [2]
)
try flow.verify(in: network, from: 0, to: 2, capacity: .uniform(3))
print(flow.flowValue)  // 3
```

Each occurrence in the edge list contributes capacity. Equal descriptors share one flow and residual entry. Use distinct listed terminals and fixed-width integer capacities. An intermediate sum outside the integer range throws ``VerificationError/overflow``.

All these checks run only when requested. Keep the graph, its descriptors and the supplied costs stable while checking. A failed check throws a ``VerificationError``. When using `withTaskCancellation`, cancellation throws `CancellationError`.
