#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct AllPairsStorageCancellationTests {
        enum Method: CaseIterable, Sendable {
            case floydWarshall, johnson
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        private static func run<G: IncidenceGraph & VertexListGraph>(
            _ method: Method,
            in graph: G,
            ready: @escaping () -> Void
        ) -> AllPairsShortestPaths<Vertex, G.EdgeDescriptor, Int> where G.VertexDescriptor == Vertex {
            switch method {
                case .floydWarshall:
                    return graph.shortestPathsForAllPairs(
                        using: .floydWarshall(weight: .uniform(1)).observing { event in
                            if case .intermediateVertexCompleted = event { ready() }
                        }
                    )
                case .johnson:
                    return graph.shortestPathsForAllPairs(
                        using: .johnson(weight: .uniform(1)).observing { event in
                            if case .dijkstraCompleted = event { ready() }
                        }
                    )
            }
        }

        @Test(arguments: Method.allCases, [0, 1])
        func cancellationWhileStoringTheLastRow(_ method: Method, remaining: Int) async {
            await Task {
                let vertex = Vertex()
                var graph = InlineGraph<Vertex, SimpleEdge<Vertex>>()
                _ = graph.addVertex(vertex)
                // A single isolate has no edge lookups. Locate the last two writes instead
                // of assuming a fixed number of dictionary operations per strategy.
                var hashes = 0
                let full = Self.run(method, in: graph) {
                    vertex.onHash = { hashes += 1 }
                }
                vertex.onHash = nil
                #expect(hashes >= 2)
                #expect(full.distance(from: vertex, to: vertex) == .finite(0))
                _ = try? graph.withTaskCancellation { view in
                    let result = Self.run(method, in: view) {
                        vertex.onHash = {
                            hashes -= 1
                            if hashes == remaining { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    vertex.onHash = nil
                    #expect(result.distances.isEmpty && result.predecessors.isEmpty)
                }
                #expect(Task.isCancelled && hashes == remaining)
            }.value
        }
    }
#endif
