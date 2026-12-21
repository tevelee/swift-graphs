#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MaxFlowAlgorithmTests {

        // MARK: - Core Behavior

        typealias Vertex = AdjacencyList.VertexDescriptor
        typealias Arc = (from: Int, to: Int, capacity: Double)

        // Vertices 0 and 1 are the source and sink. Capacities are exactly representable.
        enum Network: CaseIterable {
            case simple, layered, uniqueCut, disconnected, singleEdge, zeroCapacity, fractionalParallel
            case rerouting, oppositeEdges

            var fixture: (arcs: [Arc], expected: Double) {
                switch self {
                    case .simple:
                        ([(0, 2, 10), (0, 3, 5), (2, 1, 8), (3, 1, 3), (2, 3, 2)], 11)
                    case .layered:
                        ([(0, 2, 10), (0, 3, 5), (2, 4, 8), (2, 5, 2), (3, 5, 3), (4, 1, 6), (5, 1, 4)], 10)
                    case .uniqueCut:
                        ([(0, 2, 10), (0, 3, 5), (2, 1, 8), (3, 1, 3)], 11)
                    case .disconnected: ([(0, 2, 10)], 0)
                    case .singleEdge: ([(0, 1, 5)], 5)
                    case .zeroCapacity: ([(0, 1, 0)], 0)
                    case .fractionalParallel: ([(0, 2, 0.25), (0, 2, 0.5), (2, 1, 1)], 0.75)
                    case .rerouting, .oppositeEdges:
                        // The first shortest path uses 2→4. Reaching flow two requires undoing it.
                        (
                            [(0, 2, 1), (0, 3, 1), (2, 4, 1), (2, 5, 1), (3, 4, 1), (4, 1, 1), (5, 1, 1)]
                                + (self == .oppositeEdges ? [(4, 2, 0), (4, 2, 0)] : []), 2
                        )
                }
            }
        }

        @Test(arguments: Network.allCases)
        func maximumFlowMatchesCut(_ network: Network) {
            let (arcs, expected) = network.fixture
            var graph = AdjacencyList()
            let last = arcs.reduce(1) { max($0, $1.from, $1.to) }
            let vertices = (0 ... last).map { _ in graph.addVertex() }
            for arc in arcs {
                graph.addEdge(from: vertices[arc.from], to: vertices[arc.to]) { $0.weight = arc.capacity }
            }
            check(graph, from: vertices[0], to: vertices[1], expected: expected)
        }

        @Test func gridBottlenecks() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            let size = 10
            let rows = (0 ..< size).map { _ in (0 ..< size).map { _ in graph.addVertex() } }
            for column in 0 ..< size {
                graph.addEdge(from: source, to: rows[0][column]) { $0.weight = 10 }
                graph.addEdge(from: rows[size - 1][column], to: sink) { $0.weight = 10 }
                for row in 0 ..< size - 1 {
                    graph.addEdge(from: rows[row][column], to: rows[row + 1][column]) {
                        $0.weight = row == 4 ? Double(column % 5 + 1) : 5
                    }
                    if column + 1 < size {
                        graph.addEdge(from: rows[row][column], to: rows[row][column + 1]) { $0.weight = 1 }
                    }
                }
            }
            // Each column carries its own share of the middle cut, twice the sum of 1...5.
            check(graph, from: source, to: sink, expected: 30)
            // The final corner has one incoming edge, and its column carries five units.
            check(graph, from: source, to: rows[size - 1][size - 1], expected: 5)
        }

        private func check(_ graph: AdjacencyList, from source: Vertex, to sink: Vertex, expected: Double) {
            let capacity = CostDefinition<AdjacencyList, Double>.property(\.weight)
            for (name, result) in [
                ("Dinic", graph.maximumFlow(from: source, to: sink, using: .dinic(capacity: capacity))),
                ("Edmonds-Karp", graph.maximumFlow(from: source, to: sink, using: .edmondsKarp(capacity: capacity))),
                ("Ford-Fulkerson", graph.maximumFlow(from: source, to: sink, using: .fordFulkerson(capacity: capacity))),
            ] {
                #expect(result.flowValue == expected, "\(name)")
                let left = result.sourceSideVertices
                let right = result.sinkSideVertices
                #expect(left.contains(source) && right.contains(sink), "\(name)")
                #expect(left.isDisjoint(with: right) && left.union(right) == Set(graph.vertices()), "\(name)")
                var cut: [AdjacencyList.EdgeDescriptor] = []
                var balance: [Vertex: Double] = [:]
                for edge in graph.edges() {
                    let from = graph.source(of: edge)!
                    let to = graph.destination(of: edge)!
                    if left.contains(from) && right.contains(to) { cut.append(edge) }
                    let flow = result.flow(through: edge)
                    balance[from, default: 0] += flow
                    balance[to, default: 0] -= flow
                    #expect(flow >= 0 && flow <= graph[edge].weight, "\(name)")
                    #expect(result.residualCapacity(of: edge) == graph[edge].weight - flow, "\(name)")
                }
                #expect(Set(result.minCutEdges) == Set(cut) && result.minCutEdges.count == cut.count, "\(name)")
                #expect(cut.reduce(0.0) { $0 + graph[$1].weight } == expected, "\(name)")
                for vertex in graph.vertices() {
                    let net = vertex == source ? expected : (vertex == sink ? -expected : 0)
                    #expect(balance[vertex, default: 0] == net, "\(name)")
                }
            }
        }
    }

    // MARK: - MaxFlowResult API Coverage

    /// Tests for `MaxFlowResult` methods not covered by the flow-conservation helper:
    /// `residualCapacity(of:)` and `isMinCutEdge(_:)`.
    struct MaxFlowResultAPITests {

        @Test func residualCapacityAndIsMinCutEdge() throws {
            // Simple s→a→t network with capacity 5 on s→a and 3 on a→t.
            // Max flow = 3 (bottleneck a→t).
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let a = graph.addVertex { $0.label = "a" }
            let t = graph.addVertex { $0.label = "t" }
            let sa = graph.addEdge(from: s, to: a)!
            graph[sa].weight = 5.0
            let at = graph.addEdge(from: a, to: t)!
            graph[at].weight = 3.0

            let result = graph.maximumFlow(
                from: s,
                to: t,
                using: .edmondsKarp(capacity: .property(\.weight))
            )

            #expect(result.flowValue == 3.0, "max flow is constrained by the 3-capacity bottleneck a→t")

            #expect(result.flow(through: sa) == 3.0, "flow through s→a equals the max flow")
            #expect(result.flow(through: at) == 3.0, "flow through a→t equals the max flow")

            // residualCapacity(of:) — the remaining capacity
            #expect(result.residualCapacity(of: sa) == 2.0, "s→a has 5−3=2 residual capacity")
            #expect(result.residualCapacity(of: at) == 0.0, "a→t is saturated, residual=0")

            // isMinCutEdge — the saturated edge a→t is in the min cut
            #expect(result.isMinCutEdge(at), "saturated a→t edge is in the minimum cut")
            #expect(!result.isMinCutEdge(sa), "s→a with residual capacity is not in the min cut")
        }
    }

    // MARK: - Observation Support

    /// Exercises all four Ford-Fulkerson events through an ordered observation chain.
    ///
    /// Graph: s→v1(cap=5), v1→t(cap=5). One augmenting path: s→v1→t.
    /// - `pathSearchStarted` fires once per iteration (once for the single augmenting path).
    /// - `edgeExamined` fires for each edge examined during the DFS/BFS path search.
    /// - `pathAugmentationStarted` fires once when the augmenting path is found.
    /// - `flowUpdated` fires for each edge in the augmenting path (2 edges: s→v1, v1→t).
    extension MaxFlowAlgorithmTests {
        @Test func fordFulkersonComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let v1 = graph.addVertex { $0.label = "v1" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: v1) { $0.weight = 5.0 }
            graph.addEdge(from: v1, to: t) { $0.weight = 5.0 }

            var examEdge1 = 0
            var examEdge2 = 0
            var augPath1 = 0
            var augPath2 = 0
            var updFlow1 = 0
            var updFlow2 = 0
            var findPath1 = 0
            var findPath2 = 0

            typealias Cases = FordFulkerson<AdjacencyList, Double>.EventCases
            let algorithm = FordFulkerson<AdjacencyList, Double>(capacity: .property(\.weight))
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.pathAugmentationStarted) { _ in augPath1 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow1 += 1 }
                .observing(Cases.pathSearchStarted) { _ in findPath1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.pathAugmentationStarted) { _ in augPath2 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow2 += 1 }
                .observing(Cases.pathSearchStarted) { _ in findPath2 += 1 }

            _ = graph.maximumFlow(
                from: s,
                to: t,
                using: algorithm
            )

            #expect(findPath1 >= 1, "pathSearchStarted fires at least once per augmenting-path iteration")
            #expect(findPath2 >= 1)
            #expect(examEdge1 >= 1, "edgeExamined fires for each edge examined during DFS search")
            #expect(examEdge2 >= 1)
            #expect(augPath1 >= 1, "pathAugmentationStarted fires when an augmenting path is found")
            #expect(augPath2 >= 1)
            #expect(updFlow1 >= 1, "flowUpdated fires for each edge in the augmenting path")
            #expect(updFlow2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(findPath1 == findPath2)
            #expect(examEdge1 == examEdge2)
            #expect(augPath1 == augPath2)
            #expect(updFlow1 == updFlow2)
        }

        /// Exercises all five Edmonds-Karp events through an ordered observation chain.
        ///
        /// Graph: s→v1(cap=5), v1→t(cap=5). One BFS-found augmenting path.
        /// - `pathSearchStarted` fires once per BFS iteration.
        /// - `levelAssigned` fires for each vertex assigned a BFS level.
        /// - `edgeExamined` fires for each edge examined during BFS.
        /// - `pathAugmentationStarted` fires when the path is augmented.
        /// - `flowUpdated` fires for each edge in the augmenting path.
        @Test func edmondsKarpComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let v1 = graph.addVertex { $0.label = "v1" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: v1) { $0.weight = 5.0 }
            graph.addEdge(from: v1, to: t) { $0.weight = 5.0 }

            var examEdge1 = 0
            var examEdge2 = 0
            var augPath1 = 0
            var augPath2 = 0
            var updFlow1 = 0
            var updFlow2 = 0
            var findPath1 = 0
            var findPath2 = 0
            var levelAssign1 = 0
            var levelAssign2 = 0

            typealias Cases = EdmondsKarp<AdjacencyList, Double>.EventCases
            let algorithm = EdmondsKarp<AdjacencyList, Double>(capacity: .property(\.weight))
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.pathAugmentationStarted) { _ in augPath1 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow1 += 1 }
                .observing(Cases.pathSearchStarted) { _ in findPath1 += 1 }
                .observing(Cases.levelAssigned) { _ in levelAssign1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.pathAugmentationStarted) { _ in augPath2 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow2 += 1 }
                .observing(Cases.pathSearchStarted) { _ in findPath2 += 1 }
                .observing(Cases.levelAssigned) { _ in levelAssign2 += 1 }

            _ = graph.maximumFlow(
                from: s,
                to: t,
                using: algorithm
            )

            #expect(findPath1 >= 1, "pathSearchStarted fires at least once per BFS iteration")
            #expect(findPath2 >= 1)
            #expect(levelAssign1 >= 1, "levelAssigned fires for each vertex assigned a BFS level")
            #expect(levelAssign2 >= 1)
            #expect(examEdge1 >= 1, "edgeExamined fires for each edge examined during BFS")
            #expect(examEdge2 >= 1)
            #expect(augPath1 >= 1, "pathAugmentationStarted fires when the path is augmented")
            #expect(augPath2 >= 1)
            #expect(updFlow1 >= 1, "flowUpdated fires for each edge in the augmenting path")
            #expect(updFlow2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(findPath1 == findPath2)
            #expect(levelAssign1 == levelAssign2)
            #expect(examEdge1 == examEdge2)
            #expect(augPath1 == augPath2)
            #expect(updFlow1 == updFlow2)
        }

        /// Exercises every emitted Dinic event through an ordered observation chain.
        ///
        /// Graph: s→v1(cap=5), v1→t(cap=5). One blocking flow iteration.
        /// - `levelGraphBuildStarted` fires once per BFS phase.
        /// - `levelAssigned` fires for each vertex assigned a level in the level graph.
        /// - `blockingFlowSearchStarted` fires once per DFS blocking-flow phase.
        /// - `flowUpdated` fires for each edge whose flow is updated.
        ///
        /// Note: `edgeExamined`, `pathAugmentationStarted`, and `edgeBlocked` are defined
        /// but are not currently emitted by the Dinic implementation.
        @Test func dinicComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let s = graph.addVertex { $0.label = "s" }
            let v1 = graph.addVertex { $0.label = "v1" }
            let t = graph.addVertex { $0.label = "t" }
            graph.addEdge(from: s, to: v1) { $0.weight = 5.0 }
            graph.addEdge(from: v1, to: t) { $0.weight = 5.0 }

            var buildLevel1 = 0
            var buildLevel2 = 0
            var levelAssign1 = 0
            var levelAssign2 = 0
            var blocking1 = 0
            var blocking2 = 0
            var updFlow1 = 0
            var updFlow2 = 0

            typealias Cases = Dinic<AdjacencyList, Double>.EventCases
            let algorithm = Dinic<AdjacencyList, Double>(capacity: .property(\.weight))
                .observing(Cases.levelGraphBuildStarted) { buildLevel1 += 1 }
                .observing(Cases.levelAssigned) { _ in levelAssign1 += 1 }
                .observing(Cases.blockingFlowSearchStarted) { blocking1 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow1 += 1 }
                .observing(Cases.levelGraphBuildStarted) { buildLevel2 += 1 }
                .observing(Cases.levelAssigned) { _ in levelAssign2 += 1 }
                .observing(Cases.blockingFlowSearchStarted) { blocking2 += 1 }
                .observing(Cases.flowUpdated) { _ in updFlow2 += 1 }

            _ = graph.maximumFlow(
                from: s,
                to: t,
                using: algorithm
            )

            #expect(buildLevel1 >= 1, "levelGraphBuildStarted fires at least once per BFS phase")
            #expect(buildLevel2 >= 1)
            #expect(levelAssign1 >= 1, "levelAssigned fires for each vertex assigned a level")
            #expect(levelAssign2 >= 1)
            #expect(blocking1 >= 1, "blockingFlowSearchStarted fires at least once per DFS phase")
            #expect(blocking2 >= 1)
            #expect(updFlow1 >= 1, "flowUpdated fires for each edge whose flow changes")
            #expect(updFlow2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(buildLevel1 == buildLevel2)
            #expect(levelAssign1 == levelAssign2)
            #expect(blocking1 == blocking2)
            #expect(updFlow1 == updFlow2)
        }
    }
#endif
