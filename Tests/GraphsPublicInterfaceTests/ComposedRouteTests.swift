#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct ComposedRouteTests {
        private enum Fare: EdgeProperty { static let defaultValue: UInt = 0 }
        private struct Link: EdgeProtocol, Hashable {
            let source: Int
            let destination: Int
            let id: Int
        }

        private let endpoints = [(0, 1), (0, 1), (1, 2), (0, 2), (0, 3), (3, 2), (1, 1)]

        private func check<G: IncidenceGraph & VertexListGraph>(
            _ graph: G,
            vertices: [G.VertexDescriptor],
            edges: [G.EdgeDescriptor]
        ) throws where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
            let ids = Dictionary(uniqueKeysWithValues: zip(edges, edges.indices))
            let prices: [UInt] = [8, 10, 3, 7, 1, 1, 0]
            var reads: [Int] = []
            let fare = graph.edgeMap { edge -> UInt in
                let id = ids[edge]!
                reads.append(id)
                return prices[id]
            }.overriding([edges[1]: 2]).memoized()
            let cached = graph.memoized()
            for mask in 0 ..< 16 {
                func kept(_ id: Int) -> Bool { id >= 4 || mask & (1 << id) != 0 }
                let reverse = cached.filterEdges { kept(ids[$0]!) }
                    .induced(by: [vertices[0], vertices[1], vertices[2], vertices[4]])
                    .indexingIncomingEdges().reversed()
                    .withEdgeProperty(for: Fare.self) { edge, _ in fare[edge] }
                var visits: [G.VertexDescriptor] = []
                let row = reverse.shortestPaths(
                    from: vertices[2],
                    using: .dijkstra(weight: .map(fare)).observing(.vertexExamined) { visits.append($0) }
                ).bound(to: reverse)
                let tree = try #require(row.tree())
                // Enumerate the only three simple routes without asking the view
                // for incidences, endpoints or costs. The cheap detour uses vertex 3.
                let choices: [(cost: UInt, ids: [Int])] = [(5, [2, 1]), (7, [3]), (11, [2, 0])]
                let best = choices.first { $0.ids.allSatisfy(kept) }
                let path = row.path(to: vertices[0])
                #expect(path?.edges == best?.ids.map { edges[$0] })
                #expect(row.distance(to: vertices[0]) == (best.map { .finite($0.cost) } ?? .infinite))
                #expect(row.distance(to: vertices[4]) == .infinite)
                #expect(tree.depth(of: vertices[0]) == best?.ids.count)
                #expect(Set(visits).count == visits.count)
                for edge in path?.edges ?? [] {
                    #expect(tree[edge][Fare.self] == fare[edge])
                    #expect(tree.source(of: edge) == graph.destination(of: edge))
                    #expect(tree.destination(of: edge) == graph.source(of: edge))
                }
            }
            #expect(reads.sorted() == [0, 2, 3, 6])
        }

        @Test func indexedReverseSearchPreservesStorageIdentities() throws {
            var graph = AdjacencyList()
            let stops = (0 ..< 5).map { _ in graph.addVertex() }
            let links = try endpoints.map { pair in
                let inserted = graph.addEdge(from: stops[pair.0], to: stops[pair.1])
                return try #require(inserted)
            }
            try check(graph, vertices: stops, edges: links)
        }

        @Test func lazyRowsAreSharedAcrossEverySelection() throws {
            let links = endpoints.enumerated().map { Link(source: $1.0, destination: $1.1, id: $0) }
            var reads: [Int] = []
            let graph = LazyIncidenceGraph(edges: { (v: Int) in
                reads.append(v)
                return links.filter { $0.source == v }
            }).withVertices(0 ..< 5)
            try check(graph, vertices: Array(0 ..< 5), edges: links)
            #expect(reads == [0, 1, 2, 4])
        }
    }
#endif
