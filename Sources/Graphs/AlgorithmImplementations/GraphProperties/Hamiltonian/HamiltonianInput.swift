/// A hybrid query keeps the rows used to test the sufficient conditions for its exact fallback.
@usableFromInline
final class HamiltonianInput<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    @usableFromInline typealias Vertex = Graph.VertexDescriptor
    @usableFromInline typealias Edge = Graph.EdgeDescriptor

    @usableFromInline
    struct Row {
        // Keep incidence order (including repeats) and the original parallel edges for observations.
        @usableFromInline var neighbors: [Vertex] = []
        @usableFromInline var edges: [Edge] = []
        @usableFromInline var predecessors: Int?

        @usableFromInline init() {}
    }

    @usableFromInline let graph: Graph
    @usableFromInline let cancellation = GraphCancellation(Graph.self)
    @usableFromInline let listing: [Vertex]
    @usableFromInline let vertices: Set<Vertex>
    @usableFromInline let retainingRows: Bool
    @usableFromInline var rows: [Vertex: Row] = [:]
    private var grouped: [Vertex: [Vertex: [Edge]]] = [:]

    @usableFromInline
    init(_ graph: Graph, retainingRows: Bool = true) {
        self.graph = graph
        self.retainingRows = retainingRows
        listing = cancellation.collected(graph.vertices())
        vertices = Set(listing)
    }

    @inlinable
    func row(_ vertex: Vertex) -> Row {
        if let row = rows[vertex] { return row }
        var row = Row()
        graph.forEachDestination(from: vertex, cancellation: cancellation) { edge, next in
            guard vertices.contains(next) else { return }
            row.neighbors.append(next)
            row.edges.append(edge)
        }
        if !cancellation.hasRunOut { rows[vertex] = row }
        return row
    }

    /// The sufficient conditions never need a parallel-edge index.
    func edges(from vertex: Vertex, to next: Vertex) -> [Edge] {
        if let index = grouped[vertex] { return index[next] ?? [] }
        let row = row(vertex)
        if row.neighbors.count <= 1 { return row.neighbors.first == next ? row.edges : [] }
        var index: [Vertex: [Edge]] = [:]
        cancellation.forEach(row.neighbors.indices) { i in
            index[row.neighbors[i], default: []].append(row.edges[i])
        }
        grouped[vertex] = index
        return index[next] ?? []
    }
}

extension HamiltonianInput where Graph: BidirectionalGraph {
    /// Count distinct neighbors without loops. On undirected inputs both directions share the same incidences.
    @inlinable
    func neighborhood(of vertex: Vertex) -> (successors: Set<Vertex>, predecessors: Int) {
        var successors: Set<Vertex> = []
        if retainingRows {
            let saved = row(vertex)
            successors.reserveCapacity(min(saved.neighbors.count, listing.count))
            cancellation.forEach(saved.neighbors) { if $0 != vertex { successors.insert($0) } }
            if let count = saved.predecessors { return (successors, count) }
        } else {
            graph.forEachDestination(from: vertex, cancellation: cancellation) { _, next in
                if next != vertex && vertices.contains(next) { successors.insert(next) }
            }
        }
        var count = successors.count
        if !graph.isUndirected {
            var predecessors: Set<Vertex> = []
            guard !cancellation.hasRunOut else { return ([], 0) }
            let incoming = graph.incomingEdges(of: vertex)
            if !cancellation.hasRunOut { predecessors.reserveCapacity(min(incoming.underestimatedCount, listing.count)) }
            cancellation.forEach(incoming) { edge in
                if let previous = graph.source(of: edge), previous != vertex, vertices.contains(previous) { predecessors.insert(previous) }
            }
            count = predecessors.count
        }
        if retainingRows && !cancellation.hasRunOut {
            rows[vertex]?.predecessors = count
        }
        return (successors, count)
    }
}
