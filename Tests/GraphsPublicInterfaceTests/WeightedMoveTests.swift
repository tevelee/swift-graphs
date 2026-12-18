#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct WeightedMoveTests {
        @Test(arguments: [Double.leastNonzeroMagnitude, 1, Double.greatestFiniteMagnitude.binade / 2])
        func equalModularityDoesNotMoveAVertexBackAndForth(unit: Double) {
            var graph = AdjacencyList()
            let vertices = (0 ..< 3).map { _ in graph.addVertex() }
            var weights: [AdjacencyList.EdgeDescriptor: Double] = [:]
            for (a, b, weight) in [(2, 1, 3.0), (2, 0, 1), (1, 0, 1), (1, 0, 1)] {
                let edge = graph.addEdge(from: vertices[a], to: vertices[b])!
                weights[edge] = weight * unit
            }
            var moved: [Int] = []
            let result = graph.detectCommunities(
                using: .louvain().weighted(by: .edge { weights[$0]! }).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertices.firstIndex(of: vertex)!) }
                }
            )
            // After 0 joins 1, both {0, 1} | {2} and {0} | {1, 2} have modularity zero.
            #expect(moved == [0])
            #expect(result.communities == [[vertices[0], vertices[1]], [vertices[2]]])
            #expect(result.modularity == 0)
        }

        @Test(arguments: [5.0, 5.0.nextUp])
        func aRealGainOfOneULPStillWins(strength: Double) {
            var graph = KeyedGraph<Int, Int, Double>(vertices: 0 ..< 6, key: { $0 })
            for (a, b, weight) in [(0, 0, 6.0), (4, 5, strength), (4, 0, 2), (4, 0, 3), (1, 2, 1), (2, 3, 1), (1, 4, 1)] {
                graph.addEdge(from: a, to: b, value: weight)
            }
            var moved: [Int] = []
            _ = graph.detectCommunities(
                using: .louvain(resolution: 0).weighted(by: .value).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            // At zero resolution only internal strength matters. The two parallel links total five.
            #expect(moved == (strength == 5 ? [0, 1, 3, 5] : [0, 1, 3, 4, 0]))
        }
    }
#endif
