#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct ShortestPathOracleTests {
        struct Network: Sendable {
            let count: Int
            let arcs: [(from: Int, to: Int, weight: Double)]

            init(_ count: Int, _ arcs: [(Int, Int, Double)]) {
                self.count = count
                self.arcs = arcs
            }

            var hasParallelEdges: Bool {
                var pairs: Set<Int> = []
                return arcs.contains { !pairs.insert($0.from * count + $0.to).inserted }
            }

            static var fixtures: [Network] {
                // All directed three-vertex topologies without loops. The zero-cost
                // cycle and equal-cost alternatives exercise predecessor selection.
                let candidates: [(Int, Int, Double)] = [
                    (0, 1, 0), (1, 0, 0), (0, 2, 1), (1, 2, 1), (2, 0, 3), (2, 1, 1),
                ]
                var cases: [Network] = [
                    Network(1, []), Network(2, []),
                    Network(3, [(0, 1, 1), (0, 2, 10), (1, 2, 1)]),
                    Network(3, [(0, 1, 3), (1, 2, 4)]),
                    Network(3, [(0, 1, 2), (0, 2, 1), (2, 1, 0.5)]),
                    // Estimating only vertex 2 forces A* to reopen vertex 1.
                    Network(4, [(0, 1, 8), (0, 2, 0), (2, 1, 2), (1, 3, 8), (0, 3, 14)]),
                    Network(3, [(0, 1, 1), (1, 2, 1)]),
                    Network(2, [(0, 0, 0), (0, 1, 5)]),
                    Network(3, [(0, 1, 3), (0, 1, 1), (1, 2, 1)]),
                    Network(3, [(0, 1, 1), (0, 1, 3), (1, 2, 1)]),
                ]
                var complete: [(Int, Int, Double)] = []
                for i in 0 ..< 4 {
                    for j in 0 ..< 4 where i != j { complete.append((i, j, 1)) }
                }
                cases.append(Network(4, complete))
                for mask in 0 ..< (1 << candidates.count) {
                    let indices = candidates.indices.filter { mask & (1 << $0) != 0 }
                    cases.append(Network(3, indices.map { candidates[$0] }))
                }
                return cases
            }

            // Enumerate simple paths directly from the input, independently of
            // graph storage, relaxation order and predecessor reconstruction.
            struct Route {
                let vertices: [Int]
                let edges: [Int]
                let cost: Double
            }

            func paths(from source: Int) -> [[Route]] {
                var paths = Array(repeating: [Route](), count: count)
                func visit(_ vertex: Int, vertices: [Int], edges: [Int], cost: Double) {
                    paths[vertex].append(Route(vertices: vertices, edges: edges, cost: cost))
                    for (index, arc) in arcs.enumerated() where arc.from == vertex && !vertices.contains(arc.to) {
                        visit(arc.to, vertices: vertices + [arc.to], edges: edges + [index], cost: cost + arc.weight)
                    }
                }
                visit(source, vertices: [source], edges: [], cost: 0)
                return paths
            }
        }

        @Test(arguments: Network.fixtures)
        func shortestPathsMatchSimplePaths(network: Network) throws {
            let paths = (0 ..< network.count).map { network.paths(from: $0) }
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String) throws
            where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Equatable, G.EdgeProperties == EdgePropertyValues {
                let vertices = (0 ..< network.count).map { _ in graph.addVertex() }
                var edges: [G.EdgeDescriptor] = []
                for arc in network.arcs {
                    let edge = graph.addEdge(from: vertices[arc.from], to: vertices[arc.to]) { $0.weight = arc.weight }
                    let inserted = try #require(edge)
                    try #require(!edges.contains(inserted))
                    edges.append(inserted)
                }
                for i in vertices.indices {
                    let source = vertices[i]
                    let routes = paths[i]
                    let search = Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight)))
                    let last = search.reduce(into: nil) { $0 = $1 }
                    let result = try #require(last)
                    for j in vertices.indices {
                        let target = vertices[j]
                        let context: Comment = "\(backend), \(i) → \(j)"
                        let minimum = routes[j].map(\.cost).min()
                        let best = routes[j].filter { $0.cost == minimum }
                        #expect(result.distance(to: target) == (minimum.map { .finite($0) } ?? .infinite), context)

                        func matches(_ path: Path<G.VertexDescriptor, G.EdgeDescriptor>?) -> Bool {
                            guard let path else { return best.isEmpty }
                            guard path.source == source, path.destination == target else { return false }
                            return best.contains { route in
                                path.vertices == route.vertices.map { vertices[$0] } && path.edges == route.edges.map { edges[$0] }
                            }
                        }
                        let direct = graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
                        let bidirectional = graph.shortestPath(
                            from: source,
                            to: target,
                            using: .bidirectionalDijkstra(weight: .nonnegative(.property(\.weight)))
                        )
                        #expect(matches(direct), context)
                        #expect(matches(bidirectional), context)
                        #expect(matches(result.shortestPath(to: target, in: graph)), context)

                        func aStar(_ heuristic: Heuristic<G, Double>) -> Path<G.VertexDescriptor, G.EdgeDescriptor>? {
                            graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(.property(\.weight)), heuristic: heuristic))
                        }
                        #expect(matches(aStar(.uniform(0))), context)
                        // The exact remaining cost at just one vertex is admissible,
                        // but dropping to zero at its neighbors can break consistency.
                        for pivot in vertices.indices where pivot != i && pivot != j {
                            guard let estimate = paths[pivot][j].map(\.cost).min(), estimate > 0 else { continue }
                            let guided = aStar(.init { vertex, _ in vertex == vertices[pivot] ? estimate : 0 })
                            #expect(matches(guided), "\(backend), \(i) → \(j), heuristic at \(pivot)")
                        }
                    }
                }
            }

            var list = AdjacencyList()
            try check(&list, "List")
            // The matrix stores only one edge per ordered pair.
            if !network.hasParallelEdges {
                var matrix = AdjacencyMatrix()
                try check(&matrix, "Matrix")
            }
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var csr = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                var coo = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                try check(&csr, "CSR")
                try check(&coo, "COO")
            #endif
        }
    }
#endif
