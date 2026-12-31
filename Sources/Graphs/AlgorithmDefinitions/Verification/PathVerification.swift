extension GraphPath where Vertex: Hashable, Edge: Equatable {
    /// Checks that every vertex is listed and each saved edge still joins the recorded vertices in traversal order.
    ///
    /// Repeated vertices and edges are allowed. A path with no edges needs only its starting vertex.
    /// The check uses descriptor equality and makes no claim about cost or optimality.
    /// - Throws: `VerificationError.invalidPath` for a missing vertex or invalid step.
    /// - Complexity: O(V + P + D) expected time for P steps and D outgoing incidences counted once per
    ///   visit to their source, assuming constant-time endpoint lookups. Each row is opened at most once.
    ///   Uses O(P + 1) extra space.
    @inlinable
    public func verify<G: IncidenceGraph<Vertex, Edge> & VertexListGraph>(in graph: G) throws {
        let cancellation = GraphCancellation(G.self)
        try cancellation.checking {
            guard vertices.count == edges.count + 1, vertices.first == source else { throw VerificationError.invalidPath }
            try cancellation.check()
            guard vertices.last == destination else { throw VerificationError.invalidPath }
            var missing: Set<Vertex> = []
            for vertex in vertices {
                try cancellation.check()
                missing.insert(vertex)
            }
            try cancellation.check()
            for vertex in cancellation.elements(graph.vertices()) {
                missing.remove(vertex)
                if missing.isEmpty { break }
            }
            try cancellation.check()
            guard missing.isEmpty else { throw VerificationError.invalidPath }

            func check(_ edge: Edge, at index: Int) throws {
                try cancellation.check()
                let start = graph.source(of: edge)
                try cancellation.check()
                guard start == vertices[index] else { throw VerificationError.invalidPath }
                try cancellation.check()
                let end = graph.destination(of: edge)
                try cancellation.check()
                guard end == vertices[index + 1] else { throw VerificationError.invalidPath }
            }

            // Direct ordered and COO stores look up live endpoints by descriptor.
            // Asking them for each outgoing row would scan the whole store repeatedly.
            if graph is any ScannedIncidences {
                for index in edges.indices { try check(edges[index], at: index) }
                return
            }

            // Other graphs may read endpoints straight from an absent descriptor.
            // Match live incidences against all visits to their source in a single pass.
            var visits: [Vertex: [Int]] = [:]
            for index in edges.indices {
                try cancellation.check()
                visits[vertices[index], default: []].append(index)
            }
            for index in edges.indices {
                try cancellation.check()
                let vertex = vertices[index]
                guard var pending = visits.removeValue(forKey: vertex) else { continue }
                try cancellation.check()
                for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                    try pending.removeAll { step in
                        try cancellation.check()
                        guard edges[step] == edge else { return false }
                        try check(edge, at: step)
                        return true
                    }
                    if pending.isEmpty { break }
                }
                guard pending.isEmpty else { throw VerificationError.invalidPath }
            }
        }
    }
}
