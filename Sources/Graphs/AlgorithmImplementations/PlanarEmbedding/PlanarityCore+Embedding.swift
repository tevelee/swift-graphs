extension PlanarityCore {
    /// Keep the indexed rotation for drawing. Only translate it into vertex
    /// descriptors or minimize a certificate if the caller needs the public result.
    static func rotation<Graph>(
        _ graph: Graph,
        reportingTo report: ((PlanarEmbeddingResult<Graph.VertexDescriptor>) -> Void)?
    ) -> (vertices: [Graph.VertexDescriptor], neighbors: [[Int]])?
    where
        Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
        Graph.VertexDescriptor: Hashable
    {
        // The first 3V − 5 distinct simple edges already contain an obstruction.
        // Neither the drawing nor its certificate needs the rest of the listing.
        guard !graph.hasRunOut, let indexed = indexed(graph, stopAtDensityViolation: true) else { return nil }
        let engine = LeftRightPlanarity(n: indexed.vertices.count, adj: indexed.adjacency)
        guard let rotation = engine.planarEmbedding() else {
            if let report, !graph.hasRunOut, let certificate = kuratowski(indexed, while: { !graph.hasRunOut }), !graph.hasRunOut {
                report(.nonPlanar(certificate))
            }
            return nil
        }
        if let report {
            var rotationSystem: [Graph.VertexDescriptor: [Graph.VertexDescriptor]] = [:]
            rotationSystem.reserveCapacity(rotation.count)
            for (index, neighbors) in rotation.enumerated() {
                guard !graph.hasRunOut else { return nil }
                rotationSystem[indexed.vertices[index]] = neighbors.map { indexed.vertices[$0] }
            }
            guard !graph.hasRunOut else { return nil }
            report(.planar(PlanarEmbedding(rotationSystem: rotationSystem)))
        }
        return graph.hasRunOut ? nil : (indexed.vertices, rotation)
    }

    /// Whether the subgraph on `n` vertices induced by `edges` is planar.
    private static func isPlanar(vertexCount n: Int, edges: [(a: Int, b: Int)]) -> Bool {
        var adjacency = Array(repeating: [Int](), count: n)
        for edge in edges {
            adjacency[edge.a].append(edge.b)
            adjacency[edge.b].append(edge.a)
        }
        return LeftRightPlanarity(n: n, adj: adjacency).isPlanar()
    }

    /// Extracts a minimal non-planar subgraph (a K5 or K3,3 subdivision) from a graph already
    /// known to be non-planar, by greedy edge minimization: an edge is dropped only if the
    /// graph stays non-planar without it. The result is edge-minimal, hence a Kuratowski
    /// subdivision (Kuratowski's theorem). An interrupted pass yields no certificate.
    static func kuratowski<Vertex: Hashable>(
        _ indexed: IndexedGraph<Vertex>,
        while shouldContinue: () -> Bool
    ) -> KuratowskiSubgraph<Vertex>? {
        let n = indexed.vertices.count
        // Every vertex of a subdivision has degree at least two.
        // Peel pendant trees before trying individual edge deletions.
        var degree = indexed.adjacency.map(\.count)
        var leaves = degree.indices.filter { degree[$0] == 1 }
        while let leaf = leaves.popLast() {
            guard shouldContinue() else { return nil }
            degree[leaf] = 0
            for neighbor in indexed.adjacency[leaf] where degree[neighbor] > 0 {
                degree[neighbor] -= 1
                if degree[neighbor] == 1 { leaves.append(neighbor) }
            }
        }

        var edges: [(a: Int, b: Int)] = []
        edges.reserveCapacity(indexed.edgeCount)
        for a in 0 ..< n where degree[a] > 0 {
            guard shouldContinue() else { return nil }
            for b in indexed.adjacency[a] where a < b && degree[b] > 0 {
                edges.append((a, b))
            }
        }

        // Untested edges form a prefix. A necessary edge stays necessary
        // after any later deletions, so keep it at the end of the array.
        for index in edges.indices.reversed() {
            if edges.count == 9 { break }  // No smaller simple graph can be nonplanar.
            guard shouldContinue() else { return nil }
            edges.swapAt(index, edges.count - 1)
            let edge = edges.removeLast()
            if isPlanar(vertexCount: n, edges: edges) {
                edges.append(edge)
            } else {
                degree[edge.a] -= 1
                degree[edge.b] -= 1
            }
        }

        let branchIndices = degree.indices.filter { degree[$0] >= 3 }
        let kind: KuratowskiSubgraph<Vertex>.Kind = branchIndices.count == 5 ? .k5 : .k33

        return KuratowskiSubgraph(
            kind: kind,
            branchVertices: branchIndices.map { indexed.vertices[$0] },
            edges: edges.map { [indexed.vertices[$0.a], indexed.vertices[$0.b]] }
        )
    }
}
