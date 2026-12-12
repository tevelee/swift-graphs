import Graphs

typealias SmallGraph = InlineGraph<Int, SimpleEdge<Int>>

/// Every directed graph on the given number of vertices, including loops.
func smallDirectedGraphs(vertexCount: Int) -> [SmallGraph] {
    smallGraphs(vertexCount: vertexCount) { _, _ in true }
}

/// Every acyclic graph whose edges go from a lower vertex to a higher one.
func smallAcyclicGraphs(vertexCount: Int) -> [SmallGraph] {
    smallGraphs(vertexCount: vertexCount) { $0 < $1 }
}

private func smallGraphs(vertexCount: Int, allowing isAllowed: (Int, Int) -> Bool) -> [SmallGraph] {
    let pairs = (0 ..< vertexCount).flatMap { source in
        (0 ..< vertexCount).filter { isAllowed(source, $0) }.map { (source: source, destination: $0) }
    }
    return (0 ..< (1 << pairs.count)).map { mask in
        let edges = pairs.indices.filter { mask & (1 << $0) != 0 }.map { pairs[$0] }
        return SmallGraph(vertices: 0 ..< vertexCount) { vertex in
            edges.filter { $0.source == vertex }.map(\.destination)
        }
    }
}

/// Lists the edges of every route of at most `limit` steps by following each edge in turn.
func routes(in graph: SmallGraph, from source: Int, to destination: Int, limit: Int = 8) -> [[SimpleEdge<Int>]] {
    guard limit >= 0 else { return [] }
    let onward = graph.outgoingEdges(of: source).flatMap { edge in
        routes(in: graph, from: edge.destination, to: destination, limit: limit - 1).map { [edge] + $0 }
    }
    return source == destination ? [[]] + onward : onward
}
