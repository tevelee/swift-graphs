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

        /// Returns nil if the total does not fit the weight type, as other route queries do.
        @inlinable
        func path(to destination: Vertex, cancellation: GraphCancellation) -> GraphPath<Vertex, Edge>? {
            guard !cancellation.hasRunOut, case .finite = total(at: destination).cost else { return nil }
            var vertices = [destination]
            var edges: [Edge] = []
            var current = destination
            // Each predecessor consumes a distinct label. A stale or custom
            // order can otherwise leave a cycle in the predecessor chain.
            while let step = best[current]?.via {
                guard !cancellation.hasRunOut, edges.count < best.values.count else { return nil }
                edges.append(step.edge)
                vertices.append(step.source)
                current = step.source
            }
            guard !cancellation.hasRunOut else { return nil }
            vertices.reverse()
            edges.reverse()
            return GraphPath(source: current, destination: destination, vertices: vertices, edges: edges)
        }
    }
#endif
