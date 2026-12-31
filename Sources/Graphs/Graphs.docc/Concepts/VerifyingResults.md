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
    let affected = dependencies.fromAnyOf(result.cycleVertices).reachableVertices()
    print(affected.sorted())  // ["App", "Core", "UI"]
}
```

This checks one directed cycle, with an implicit edge from the last vertex to the first. Another independent cycle may block tasks outside that reachable set. A cyclic result provides no guarantee about the order of its other vertices.

For a bipartition, direction is irrelevant. Every edge requires different sides for its endpoints. A triangle violates that rule even when all its edges point forward.

```swift
let triangle = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
try triangle.verify(oddCycle: [0, 1, 2])

let path = InlineGraph(edges: [(0, 1), (2, 1)])
try path.verify(bipartition: (left: [0, 2], right: [1]))
if let sides = path.bipartition() {
    let updated = InlineGraph(edges: [(0, 1), (2, 1), (1, 2)])
    try updated.verify(bipartition: sides)
}
```

List each cycle vertex once. A single vertex proves an odd cycle only when it has a self-loop. A bipartition must include isolated vertices too.

Cycle verification checks that every vertex is listed before opening any outgoing rows. A directed cycle needs an edge to the next vertex in each row. An odd cycle accepts either direction. In the triangle above, the rows for 0 and 1 already prove all three steps, so the verifier skips the row for 2. Each row is opened at most once.

When checking a bipartition, order or cycle, the verifier checks the source of each edge it reads from an outgoing row. If the source is missing or belongs to a different row, verification stops before reading the destination. For example, an edge from 1 to 0 in the outgoing row of 0 cannot prove a self-loop at 0.

On an adjacency list with unindexed ordered or COO edge storage, asking for one outgoing row scans the entire store. To check a bipartition, coloring, topological order or cycle, the verifier reads the stored endpoints in a single pass. It skips removed edges and stops once it has found every step of a cycle.

## Recheck an exam schedule

A saved coloring assigns a time slot to each exam. Each edge represents a pair
of exams that a student needs to take. Check the assignments again when
enrollment changes, even if the original schedule was proper.

```swift
let exams = ["Math", "Physics", "Chemistry", "History"]
let schedule = GraphColoring(
    vertexColors: ["Math": "AM", "Physics": "PM", "Chemistry": "AM", "History": "AM"],
    isProper: true
)
let conflicts = InlineGraph(vertices: exams, edges: [("Math", "Physics"), ("Chemistry", "Physics")])
try schedule.verify(in: conflicts)
```

Adding an edge between Math and Chemistry would throw `VerificationError.invalidPartition`
because both use the morning slot. History needs a slot even though it has no conflicts.
The check uses the saved assignments and the supplied graph. It leaves `isProper`
unchanged and makes no claim about the fewest slots needed.

Verification works in Core. Enable Analysis to compute a new coloring with
`conflicts.coloring()`.

## Restore pairs without a bipartition

Any two of three players can play each other. Their triangle has no bipartition. Given the selected games, you can still look up each player’s opponent and see who sits out.

```swift
import Graphs

let players = InlineGraph(edges: [("Ada", "Bea"), ("Bea", "Cy"), ("Cy", "Ada")])
let selected = players.outgoingEdges(of: "Cy")
if let round = GeneralMatchingResult(matchingEdges: selected, in: players) {
    print(round["Ada"] == "Cy")         // true
    print(round.isUnmatched("Bea"))     // true
}
```

Supply live edge descriptors. The initializer reads the vertices once and looks up the selected endpoints. It returns `nil` for a loop, a missing or unlisted endpoint, or a player scheduled twice. An empty selection leaves every player unmatched.

This checks the structure of the pairs. A graph that reads endpoints directly from a descriptor can resolve an edge even after its removal. The initializer does not check edge membership or prove that the round includes as many games as possible.

## Explain a shortage

You can check a saved matching or flow in Core. Enable the Optimization trait to compute one with `jobs.maximumMatching()` or `network.flow(from: source, to: sink).maximum(capacity: capacity)`.

A job board can supply workers, jobs and outgoing offers without building a third list of all participants. The verifier reads each partition once. If the board also provides a vertex list, the verifier checks that it includes exactly the same people and jobs, including those with no offers.

Verifying a bipartite matching returns a minimum vertex cover. Edge descriptors need only conform to `Equatable` so the verifier can distinguish parallel offers for the same pair. Every eligible pair touches the cover. Since matched pairs have disjoint endpoints, the cover bounds the number of pairs from above. A matching of the same size attains that bound.

```swift
import Graphs

let shifts = InlineGraph(edges: [("Ada", "Mon"), ("Bea", "Mon"), ("Cy", "Tue")])
let slots: Set<String> = ["Mon", "Tue"]
let selected = shifts.edges().lazy.filter { $0.source == "Ada" || $0.source == "Cy" }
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

If every worker has a job, the workers themselves form a minimum cover.
The verifier checks every offer and confirms each selected edge still
connects the same pair. It can then return the left partition without
saving a second copy of the offers to look for an augmenting path.

An offer can point from a worker to a job or from a job to a worker.
In either direction, its source must match the outgoing row that supplied it.
If the source is missing or disagrees with the row, verification throws
``VerificationError/invalidPartition`` before looking up the destination.

When a worker is still looking for a job, the search needs to know which
jobs each worker can take. Ten shifts for the same worker and job give
the search one choice. The verifier still checks that the exact shift
in the saved matching remains available. A different shift for the same
pair cannot replace it.

Some stores reuse edge descriptors after removal. If a replacement connects
the same pair and has the same descriptor, verification cannot distinguish
it from the original offer. Use a stable shift identifier when that distinction
matters. See <doc:ChoosingStorageBackend>.

## Check a flow against its cut

A feasible flow and a separating cut with the same capacity prove optimality. Supply the original capacities so the verifier can sum the crossing edges independently.

Here two parallel edges can carry a total of six units to vertex 1. Only three units can reach vertex 2. A saved flow that sends three units leaves three units of capacity on the first leg and none on the second.

```swift
import Graphs

let connections = [[1, 1], [2], []]
let network = LazyIncidenceGraph(neighbors: { connections[$0] }).withVertices(connections.indices)
let first = SimpleEdge(source: 0, destination: 1)
let last = SimpleEdge(source: 1, destination: 2)
let cut = MinimumCutResult(cutWeight: 3, partitionA: [0, 1], partitionB: [2], cutEdges: [last])
let flow = MaximumFlowResult(
    edgeFlows: [first: 3, last: 3],
    residualCapacities: [first: 3, last: 0],
    cut: cut
)
try flow.verify(in: network, from: 0, to: 2, capacity: .uniform(3))
print(flow.flowValue)  // 3
```

The cut supplies the flow value and both sides of the network. Put the source in partition A and the sink in partition B. List each crossing from A to B. The flow shares the cut's membership index, so a cut built with an undirected graph keeps both directions available to `flow.isCutEdge(_:)`.

The verifier uses the edge list when the network provides one. Otherwise, it reads each distinct vertex's outgoing edges once. List every vertex, including isolated pumps, and supply all the pipes so the verifier can detect changes since the flow was saved.

If a pipe starts at an unlisted pump or appears in the wrong outgoing row, verification throws ``VerificationError/invalidFlow`` before asking for its destination or capacity.

Each occurrence contributes capacity. Equal descriptors share one flow and residual entry. Use distinct listed terminals and fixed-width integer capacities. An intermediate sum outside the integer range throws ``VerificationError/overflow``.

An undirected road can carry flow in either direction. A saved result that sends positive flow both ways on the same road throws ``VerificationError/invalidFlow``, even if the two amounts cancel at each vertex. Two distinct parallel roads can carry flow in opposite directions.

An undirected loop has two incidences in the same row and contributes capacity once. Without an edge list, use the first incidence of each loop pair as its descriptor when saving the flow.

All these checks run only when requested. Keep the graph, its descriptors and the supplied costs stable while checking. A failed check throws a ``VerificationError``. When using `withTaskCancellation`, cancellation throws `CancellationError`.
