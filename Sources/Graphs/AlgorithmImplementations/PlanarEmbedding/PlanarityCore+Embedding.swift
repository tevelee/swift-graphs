extension PlanarityCore {
    /// An unordered vertex-index pair `{a, b}` with `a < b`, used as an edge key.
    struct IndexPair: Hashable {
        let a: Int
        let b: Int
        init(_ x: Int, _ y: Int) {
            a = min(x, y)
            b = max(x, y)
        }
    }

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
        guard !graph.hasRunOut, let indexed = indexed(graph) else { return nil }
        let engine = LeftRightPlanarity(n: indexed.vertices.count, adj: indexed.adjacency)
        guard let rotation = engine.planarEmbedding() else {
            if let report, !graph.hasRunOut {
                let certificate = kuratowski(indexed, while: { !graph.hasRunOut })
                if !graph.hasRunOut { report(.nonPlanar(certificate)) }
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
    private static func isPlanar(vertexCount n: Int, edges: Set<IndexPair>) -> Bool {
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
    /// subdivision (Kuratowski's theorem). It is larger when the condition stops holding before every edge was tried.
    static func kuratowski<Vertex: Hashable>(
        _ indexed: IndexedGraph<Vertex>,
        while shouldContinue: () -> Bool
    ) -> KuratowskiSubgraph<Vertex> {
        let n = indexed.vertices.count
        var edges = Set<IndexPair>()
        for a in 0 ..< n {
            for b in indexed.adjacency[a] where a < b {
                edges.insert(IndexPair(a, b))
            }
        }

        var current = edges
        for edge in edges {
            guard shouldContinue() else { break }
            var candidate = current
            candidate.remove(edge)
            if !isPlanar(vertexCount: n, edges: candidate) {
                current = candidate
            }
        }

        // Classify by branch-vertex count: 5 branch vertices => K5, 6 => K3,3.
        var degree: [Int: Int] = [:]
        for edge in current {
            degree[edge.a, default: 0] += 1
            degree[edge.b, default: 0] += 1
        }
        let branchIndices = degree.filter { $0.value >= 3 }.map(\.key)
        let kind: KuratowskiSubgraph<Vertex>.Kind = branchIndices.count == 5 ? .k5 : .k33

        return KuratowskiSubgraph(
            kind: kind,
            branchVertices: branchIndices.map { indexed.vertices[$0] },
            edges: current.map { [indexed.vertices[$0.a], indexed.vertices[$0.b]] }
        )
    }
}
