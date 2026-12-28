func checkProductRow<G: IncidenceGraph>(_ graph: G, expected: Int)
where G.VertexDescriptor == Pair<Int, Int>, G.EdgeDescriptor == SimpleEdge<Pair<Int, Int>> {
    var total = 0
    for edge in graph.outgoingEdges(of: .init(0, 0)) {
        total += edge.destination.first + edge.destination.second
    }
    precondition(total == expected)
}

let width = 64
let edges = Array(1 ... width)
let stored = ProductStar(edges: edges, removed: false)
let streamed = StreamedProductStar(edges: edges)
let sum = width * (width + 1) / 2
checkProductRow(stored.products(with: streamed).tensor(), expected: 2 * width * sum)
checkProductRow(streamed.products(with: stored).tensor(), expected: 2 * width * sum)
checkProductRow(stored.products(with: streamed).strong(), expected: 2 * (width + 1) * sum)
checkProductRow(streamed.products(with: stored).strong(), expected: 2 * (width + 1) * sum)
