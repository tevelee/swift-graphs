#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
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

            @inlinable init() {}
        }

        @usableFromInline let graph: Graph
        @usableFromInline let cancellation = GraphCancellation(Graph.self)
        @usableFromInline let listing: [Vertex]
        @usableFromInline let vertices: Set<Vertex>
        @usableFromInline let retainingRows: Bool
        @usableFromInline var rows: [Vertex: Row] = [:]
        @usableFromInline
        struct Choices {
            @usableFromInline var destinations: [Vertex] = []
            @usableFromInline var edges: [Vertex: [Edge]] = [:]

            @inlinable init() {}
        }
        @usableFromInline var grouped: [Vertex: Choices] = [:]

        @inlinable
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

        /// Parallel edges lead to the same remaining vertex search. Keep the first
        /// encounter order and every descriptor for observation and reconstruction.
        @inlinable
        func destinations(from vertex: Vertex) -> [Vertex] {
            let row = row(vertex)
            guard row.neighbors.count > 1 else { return row.neighbors }
            if let choices = grouped[vertex] { return choices.destinations }
            return group(from: vertex, row: row).destinations
        }

        @inlinable
        func edges(from vertex: Vertex, to next: Vertex) -> [Edge] {
            if let choices = grouped[vertex] { return choices.edges[next] ?? [] }
            let row = row(vertex)
            if row.neighbors.count <= 1 { return row.neighbors.first == next ? row.edges : [] }
            return group(from: vertex, row: row).edges[next] ?? []
        }

        @inlinable
        func group(from vertex: Vertex, row: Row) -> Choices {
            var choices = Choices()
            let capacity = min(row.neighbors.count, listing.count)
            choices.destinations.reserveCapacity(capacity)
            choices.edges.reserveCapacity(capacity)
            cancellation.forEach(row.neighbors.indices) { i in
                let next = row.neighbors[i]
                choices.edges[next, default: []].append(row.edges[i])
                if choices.edges.count > choices.destinations.count { choices.destinations.append(next) }
            }
            grouped[vertex] = choices
            return choices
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
#endif
