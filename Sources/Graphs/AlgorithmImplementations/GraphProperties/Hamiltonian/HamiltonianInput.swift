/// A hybrid query keeps the rows used to test the sufficient conditions for its exact fallback.
@usableFromInline
final class HamiltonianInput<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    typealias Vertex = Graph.VertexDescriptor
    typealias Edge = Graph.EdgeDescriptor

    struct Row {
        // Keep incidence order (including repeats) and the original parallel edges for observations.
        var neighbors: [Vertex] = []
        var edges: [Vertex: [Edge]] = [:]
    }

    private let graph: Graph
    let cancellation = GraphCancellation(Graph.self)
    let listing: [Vertex]
    let vertices: Set<Vertex>
    private var rows: [Vertex: Row] = [:]

    private let retainingRows: Bool
    private var predecessorCounts: [Vertex: Int] = [:]

    @usableFromInline
    init(_ graph: Graph, retainingRows: Bool = true) {
        self.graph = graph
        self.retainingRows = retainingRows
        listing = cancellation.collected(graph.vertices())
        vertices = Set(listing)
    }

    func row(_ vertex: Vertex) -> Row {
        if let row = rows[vertex] { return row }
        var row = Row()
        graph.forEachDestination(from: vertex, cancellation: cancellation) { edge, next in
            guard vertices.contains(next) else { return }
            row.neighbors.append(next)
            row.edges[next, default: []].append(edge)
        }
        if !cancellation.hasRunOut { rows[vertex] = row }
        return row
    }
}

extension HamiltonianInput where Graph: BidirectionalGraph {
    /// Count distinct neighbors without loops. On undirected inputs both directions share the same incidences.
    func neighborhood(of vertex: Vertex) -> (successors: Set<Vertex>, predecessors: Int) {
        var successors: Set<Vertex> = []
        if retainingRows {
            successors = Set(row(vertex).edges.keys)
            successors.remove(vertex)
        } else {
            graph.forEachDestination(from: vertex, cancellation: cancellation) { _, next in
                if next != vertex && vertices.contains(next) { successors.insert(next) }
            }
        }
        if graph.isUndirected { return (successors, successors.count) }
        if let count = predecessorCounts[vertex] { return (successors, count) }
        var predecessors: Set<Vertex> = []
        cancellation.forEach(graph.incomingEdges(of: vertex)) { edge in
            if let previous = graph.source(of: edge), previous != vertex, vertices.contains(previous) { predecessors.insert(previous) }
        }
        if retainingRows { predecessorCounts[vertex] = predecessors.count }
        return (successors, predecessors.count)
    }
}
