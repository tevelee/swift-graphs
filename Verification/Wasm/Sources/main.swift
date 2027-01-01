import Graphs

precondition(Int.bitWidth == 32, "Run this client with the Swift SDK for Wasm")

// A single edge near the end of the listing can overflow a flattened pair index.
let count = 50_000
let rows = LazyIncidenceGraph { (vertex: Int) in
    vertex == count - 2 ? [count - 1] : []
}.withVertices(0 ..< count)
precondition(rows.satisfiesPlanarEdgeBound())

// Exercise the edge-list projection too. Isolated vertices leave K₃,₃ nonplanar.
let left = (count - 6) ..< (count - 3)
let right = (count - 3) ..< count
let edges = left.flatMap { u in right.map { v in (u, v) } }
let listed = InlineGraph(vertices: 0 ..< count, edges: edges)
precondition(!listed.isPlanar())
print("32-bit planarity checks passed")

// Exercise both ends of a queue. The cheapest path takes three hops instead of two.
let paths = WeightedGraph<Int, Int>(edges: [(0, 1, 0), (0, 2, 1), (1, 2, 0), (2, 3, 0)])
precondition(paths.shortestDistance(from: 0, to: 3) == 2)
precondition(paths.shortestDistance(from: 0, to: 3, using: .zeroOneBFS(weight: .value)) == 0)
precondition(paths.shortestDistance(from: 0, to: 3, using: .dial(maximumEdgeWeight: 1, weight: .value)) == 0)

// A negative price selects the queue-based search for the first shipment.
let pipes = WeightedGraph<Int, Int>(edges: [(0, 1, -2), (1, 2, 1)])
let flow = pipes.minimumCostFlow(from: 0, to: 2, using: .successiveShortestPaths(capacity: .uniform(3), unitCost: .value))
precondition(flow.flowValue == 3 && flow.totalCost == -3)
print("32-bit distance and minimum-cost flow checks passed")
