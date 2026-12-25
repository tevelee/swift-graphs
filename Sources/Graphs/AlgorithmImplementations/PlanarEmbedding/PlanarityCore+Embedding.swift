#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension PlanarityCore {
        /// Keep the indexed rotation for drawing. Only translate it into vertex
        /// descriptors or minimize a certificate if the caller needs the public result.
        @inlinable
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
            guard let rotation = embedding(of: indexed.adjacency) else {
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

        /// The engine works on integers alone, so clients have nothing to specialize in it.
        @usableFromInline
        static func embedding(of adjacency: [[Int]]) -> [[Int]]? {
            LeftRightPlanarity(n: adjacency.count, adj: adjacency).planarEmbedding()
        }

        /// Whether the subgraph on `n` vertices induced by `edges` is planar.
        private static func isPlanar(vertexCount n: Int, edges: some Sequence<(a: Int, b: Int)>) -> Bool {
            var adjacency = Array(repeating: [Int](), count: n)
            for edge in edges {
                adjacency[edge.a].append(edge.b)
                adjacency[edge.b].append(edge.a)
            }
            return LeftRightPlanarity(n: n, adj: adjacency).isPlanar()
        }

        /// Marks the edges that survive when each one, from last to first, is dropped if the graph stays non-planar without it.
        ///
        /// Dropping edges never makes a planar graph non-planar. If the graph is still non-planar without a
        /// whole run of edges, it can also spare each of them in turn, so one test can settle the run.
        private static func necessaryEdges(
            among edges: [(a: Int, b: Int)],
            vertexCount n: Int,
            while shouldContinue: () -> Bool
        ) -> [Bool]? {
            var necessary = Array(repeating: false, count: edges.count)
            var kept: [(a: Int, b: Int)] = []
            // The graph is non-planar with the kept edges and the first `untested` edges.
            var untested = edges.count
            // No simple graph with fewer than nine edges is non-planar.
            while untested + kept.count > 9 {
                // Double the run until it is too long, then bisect. The first test drops
                // one edge, so a stretch of necessary edges still costs one test each.
                var tooShort = max(0, 9 - kept.count) - 1
                var step = 1
                while untested - tooShort > 1 {
                    guard shouldContinue() else { return nil }
                    let candidate = max(untested - step, (untested + tooShort) / 2)
                    if isPlanar(vertexCount: n, edges: edges[..<candidate] + kept) {
                        tooShort = candidate
                    } else {
                        untested = candidate
                        step *= 2
                    }
                }
                guard untested > 0 else { break }
                untested -= 1
                necessary[untested] = true
                kept.append(edges[untested])
            }
            for index in 0 ..< untested { necessary[index] = true }
            return necessary
        }

        /// Extracts a minimal non-planar subgraph (a K5 or K3,3 subdivision) from a graph already
        /// known to be non-planar, by greedy edge minimization: an edge is dropped only if the
        /// graph stays non-planar without it. The result is edge-minimal, hence a Kuratowski
        /// subdivision (Kuratowski's theorem). An interrupted pass yields no certificate.
        @usableFromInline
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

            guard let necessary = necessaryEdges(among: edges, vertexCount: n, while: shouldContinue) else { return nil }
            // Untested edges form a prefix, and the necessary ones collect at the end of the array.
            for index in edges.indices.reversed() {
                if edges.count == 9 { break }  // No smaller simple graph can be nonplanar.
                edges.swapAt(index, edges.count - 1)
                let edge = edges.removeLast()
                if necessary[index] {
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
#endif
