#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct WeightedMoveTests {
        @Test func parallelWeakLinksContributeTheirCombinedStrength() {
            let weak = Array(repeating: (2, 3, 0x1p-53), count: 4)
            let graph = WeightedGraph<Int, Double>(vertices: [0, 1, 2, 3], edges: [(0, 1, 0x1p1023)] + weak)
            let result = graph.communities(using: .louvain(resolution: 2).weighted(by: .value))
            // Each weak link's share rounds to zero. Together their share is 2⁻¹⁰⁷⁴.
            #expect(result.communities == [[0], [1], [2, 3]])
            #expect(result.modularity == Double.leastNonzeroMagnitude)
        }

        @Test(arguments: [false, true])
        func weakLinkPaysTheResolutionPenaltyBeforeJoining(reversed: Bool) {
            let weak = 0x1p-600
            let link = reversed ? (3, 2, weak) : (2, 3, weak)
            let graph = WeightedGraph<Int, Double>(vertices: [0, 1, 2, 3], edges: [(0, 1, 1), link])

            // Joining 2 and 3 gains w/m - resolution * (w/m)², where m = 1 + w.
            // Squaring w first would lose the entire penalty.
            for resolution in [0x1p599, 0x1p601] {
                var moves: [Int] = []
                let result = graph.communities(
                    using: .louvain(resolution: resolution).weighted(by: .value).observing { event in
                        if case .vertexMoved(let vertex, _) = event { moves.append(vertex) }
                    }
                )
                let joins = resolution == 0x1p599
                #expect(moves == (joins ? [2] : []))
                #expect(result.communities == (joins ? [[0], [1], [2, 3]] : [[0], [1], [2], [3]]))
                #expect(result.modularity == (joins ? weak / 2 : 0))
            }
        }

        @Test func highResolutionPenalizesAWeakLoopAtEveryPhase() {
            let weak = 0x1p-600
            let graph = WeightedGraph<Int, Double>(vertices: [0, 1, 2], edges: [(0, 1, 1), (2, 2, weak)])
            var scores: [Double] = []
            let result = graph.communities(
                using: .louvain(resolution: 0x1p601).weighted(by: .value).observing { event in
                    if case .iterationCompleted(_, let modularity) = event { scores.append(modularity) }
                }
            )
            #expect(scores == [-weak])
            #expect(result.modularity == -weak)
        }

        @Test func scalingThePenaltyLeavesRoomForLargeVolumes() {
            let maximum = Double.greatestFiniteMagnitude
            let graph = WeightedGraph<Int, Double>(vertices: [0, 1, 2], edges: [(0, 0, maximum), (1, 1, maximum), (2, 2, maximum)])
            let result = graph.communities(using: .louvain(resolution: maximum).weighted(by: .value))
            #expect(result.communityCount == 3)
            #expect(abs(result.modularity / (-maximum / 3) - 1) < 1e-14)
        }

        @Test(arguments: [false, true])
        func tiedLinksAndRepeatedNeighborsUseOnlyTheCurrentVertex(reversed: Bool) {
            var graph = KeyedGraph<Int, Int, Double>(vertices: 0 ..< 6, key: { $0 })
            var arcs: [(Int, Int, Double)] = [
                (0, 2, 3), (0, 1, 0.5), (0, 1, 0.5), (1, 0, 2),
                (3, 0, 1), (3, 5, 2), (4, 4, 1),
            ]
            if reversed { arcs.reverse() }
            for (u, v, weight) in arcs { graph.addEdge(from: u, to: v, value: weight) }

            var moves: [[Int]] = []
            let result = graph.communities(
                using: .louvain(resolution: 0).weighted(by: .value).observing { event in
                    if case .vertexMoved(let vertex, let community) = event { moves.append([vertex, community]) }
                }
            )
            // At vertex 0 the parallel and reverse arcs to 1 tie the link to 2.
            // At vertex 3 that same community contributes only the unit link to 0.
            // That link then joins the two groups, because nothing speaks against it at zero resolution.
            #expect(moves == [[0, 1], [2, 1], [3, 5], [0, 5], [1, 5], [2, 5]])
            #expect(result.communities == [[0, 1, 2, 3, 5], [4]])
            #expect(result.modularity == 1)
        }

        @Test(arguments: [Double(1).nextDown, 1, Double(1).nextUp], [false, true])
        func proportionalRowsRespectTheResolutionBoundary(resolution: Double, transposed: Bool) {
            var graph = KeyedGraph<Int, Int, Double>(vertices: 0 ..< 2, key: { $0 })
            for i in 0 ..< 2 {
                for j in 0 ..< 2 {
                    let weight = i == 0 ? 134_217_729.0 : 1.0
                    graph.addEdge(from: transposed ? j : i, to: transposed ? i : j, value: weight)
                }
            }

            var moved: [Int] = []
            let result = graph.communities(
                using: .louvain(resolution: resolution).weighted(by: .value).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            // Each edge equals its expected weight. Joining gains exactly (1 - resolution) / 2.
            #expect(moved == (resolution < 1 ? [0] : []))
            #expect(result.communities == (resolution < 1 ? [[0, 1]] : [[0], [1]]))
            if resolution == 1 { #expect(result.modularity == 0) }
        }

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
            let result = graph.communities(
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
            _ = graph.communities(
                using: .louvain(resolution: 0).weighted(by: .value).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moved.append(vertex) }
                }
            )
            // At zero resolution only internal strength matters. The two parallel links total five.
            // The link from 1 to 4 then joins {0, 4, 5} to the other vertices as a whole.
            #expect(moved == (strength == 5 ? [0, 1, 3, 5] : [0, 1, 3, 4, 0]) + [0, 4, 5])
        }
    }
#endif
