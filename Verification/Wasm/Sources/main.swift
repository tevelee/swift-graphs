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
