#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The best known route to each vertex, filled in by visiting vertices in topological order.
    @usableFromInline
    struct DAGPathLabels<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline typealias Total = RelaxationDistance<Weight>
        @usableFromInline var best = SparsePropertyMap<Vertex, (total: Total, via: (edge: Edge, source: Vertex))>()

        @inlinable
        init() {}

        @inlinable
        func total(at vertex: Vertex) -> Total {
            best[vertex]?.total ?? .zero
        }

        @inlinable
        mutating func restartIfNegative(at vertex: Vertex) {
            if total(at: vertex) < .zero { best[vertex] = nil }
        }

        @inlinable
        mutating func relax(_ edge: Edge, from source: Vertex, to destination: Vertex, weight: Weight, preferring better: (Total, Total) -> Bool) {
            let candidate = total(at: source) + Total(weight)
            if let known = best[destination], !better(candidate, known.total) { return }
            best[destination] = (candidate, (edge, source))
        }

        @inlinable
        func path(to destination: Vertex) -> Path<Vertex, Edge> {
            var vertices = [destination]
            var edges: [Edge] = []
            var current = destination
            while let step = best[current]?.via {
                edges.append(step.edge)
                vertices.append(step.source)
                current = step.source
            }
            return Path(source: current, destination: destination, vertices: vertices.reversed(), edges: edges.reversed())
        }
    }
#endif
