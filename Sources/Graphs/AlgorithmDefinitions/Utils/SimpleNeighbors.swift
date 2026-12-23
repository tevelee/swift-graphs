/// The distinct neighbors of each vertex, whatever the direction of the edges. Loops and repeated edges are left out.
@usableFromInline
struct SimpleNeighbors<Vertex: Hashable> {
    @usableFromInline let vertices: [Vertex]
    /// The positions of the neighbors in `vertices`, in increasing order.
    @usableFromInline let rows: [[Int]]
    @usableFromInline let hasLoop: [Bool]

    /// Interrupted work leaves out some neighbors.
    @inlinable
    init<Graph: IncidenceGraph & VertexListGraph>(_ graph: Graph) where Graph.VertexDescriptor == Vertex {
        let cancellation = GraphCancellation(Graph.self)
        var vertices: [Vertex] = []
        var numbers: [Vertex: Int] = [:]
        for vertex in cancellation.elements(graph.vertices()) where numbers.updateValue(vertices.count, forKey: vertex) == nil {
            vertices.append(vertex)
        }
        var rows = [[Int]](repeating: [], count: vertices.count)
        var hasLoop = [Bool](repeating: false, count: vertices.count)
        for (number, vertex) in vertices.enumerated() {
            for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                guard let neighbor = graph.destination(of: edge).flatMap({ numbers[$0] }) else { continue }
                guard neighbor != number else {
                    hasLoop[number] = true
                    continue
                }
                rows[number].append(neighbor)
                rows[neighbor].append(number)
            }
        }
        for number in rows.indices {
            guard !cancellation.hasRunOut else { break }
            rows[number].sort()
            var kept = 0
            for neighbor in rows[number] where kept == 0 || rows[number][kept - 1] != neighbor {
                rows[number][kept] = neighbor
                kept += 1
            }
            rows[number].removeSubrange(kept...)
        }
        self.vertices = vertices
        self.rows = rows
        self.hasLoop = hasLoop
    }
}
