#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    @Test func reopensAnExpandedVertexWhenAnAdmissibleHeuristicIsInconsistent() {
        var graph = AdjacencyList()
        let source = graph.addVertex()
        let junction = graph.addVertex()
        let detour = graph.addVertex()
        let goal = graph.addVertex()
        graph.addEdge(from: source, to: junction) { $0.weight = 8 }
        graph.addEdge(from: source, to: detour) { $0.weight = 0 }
        graph.addEdge(from: detour, to: junction) { $0.weight = 2 }
        graph.addEdge(from: junction, to: goal) { $0.weight = 8 }
        graph.addEdge(from: source, to: goal) { $0.weight = 14 }

        let result = graph.shortestPath(
            from: source,
            to: goal,
            using: .aStar(weight: .nonnegative(.property(\.weight)), heuristic: .init { v, _ in v == detour ? 10 : 0 })
        )
        #expect(result?.vertices == [source, detour, junction, goal])
    }

    struct AStarTests {
        @Test func composedObservationsReceiveAllEventsInOrder() throws {
            typealias Vertex = AdjacencyList.VertexDescriptor
            typealias Edge = AdjacencyList.EdgeDescriptor
            typealias Search = AStarVisits<AdjacencyList, Nonnegative<Double>, Double, Double>
            enum Step: Equatable {
                case examine(Vertex)
                case edge(Edge)
                case relax(Edge, Double)
                case reject(Edge)
                case finish(Vertex)
            }

            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let ab = try #require(graph.addEdge(from: a, to: b) { $0.weight = 1 })
            let ac = try #require(graph.addEdge(from: a, to: c) { $0.weight = 1 })
            let bc = try #require(graph.addEdge(from: b, to: c) { $0.weight = 5 })

            var order: [Int] = []
            var traces: [[Step]] = [[], []]
            func record(_ event: Search.Event, for observer: Int) {
                order.append(observer)
                switch event {
                    case .vertexExamined(let vertex): traces[observer].append(.examine(vertex))
                    case .edgeExamined(let edge): traces[observer].append(.edge(edge))
                    case .edgeRelaxed(let update): traces[observer].append(.relax(update.edge, update.newCost))
                    case .edgeNotRelaxed(let edge): traces[observer].append(.reject(edge))
                    case .vertexFinished(let vertex): traces[observer].append(.finish(vertex))
                }
            }

            Search(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)), heuristic: .uniform(0), calculateTotalCost: +)
                .observing { record($0, for: 0) }
                .observing { record($0, for: 1) }
                .forEach { _ in }

            // Either neighbor may win the tie. Each expansion must stay together.
            let root: [Step] = [.examine(a), .edge(ab), .relax(ab, 1), .edge(ac), .relax(ac, 1), .finish(a)]
            let viaB: [Step] = [.examine(b), .edge(bc), .reject(bc), .finish(b)]
            let viaC: [Step] = [.examine(c), .finish(c)]
            #expect(traces[0] == root + viaB + viaC || traces[0] == root + viaC + viaB)
            #expect(traces[0] == traces[1])
            #expect(order == traces[0].flatMap { _ in [0, 1] })
        }
    }

    #if canImport(simd)
        import simd

        extension AStarTests {

            // MARK: - Core Behavior

            @Test func findsShortestPathWithHeuristic() {
                var graph = AdjacencyList()
                let a = graph.addVertex()
                let b = graph.addVertex()
                let c = graph.addVertex()
                let d = graph.addVertex()

                graph.addEdge(from: a, to: b) { $0.weight = 1 }
                graph.addEdge(from: a, to: c) { $0.weight = 2 }
                graph.addEdge(from: c, to: d) { $0.weight = 1 }
                graph.addEdge(from: b, to: d) { $0.weight = 5 }

                let path = graph.shortestPath(
                    from: a,
                    to: d,
                    using: .aStar(
                        weight: .nonnegative(.property(\.weight)),
                        heuristic: .euclideanDistance(of: \.coordinates)
                    )
                )
                #expect(path?.vertices == [a, c, d])

                let res = AStarVisits(
                    on: graph,
                    from: a,
                    edgeWeight: .nonnegative(.property(\.weight)),
                    heuristic: .uniform(0),
                    calculateTotalCost: +
                ).first { $0.currentVertex == d }
                #expect(res?.shortestPath(to: d, in: graph)?.vertices == [a, c, d])
            }

            // MARK: - DistanceAlgorithm SIMD overloads

            /// `DistanceAlgorithm.euclidean(_: SIMD2<Double>)` (Double-specific overload) calculates
            /// the correct Euclidean distance via `simd_distance`. Also exercises `SIMD.squared()`.
            @Test func distanceAlgorithmEuclideanSIMD2Double() {
                // 3-4-5 right triangle
                let algo = DistanceAlgorithm<SIMD2<Double>, Double>.euclidean { $0 }
                #expect(algo.calculateDistance(SIMD2(0, 0), SIMD2(3, 4)) == 5.0)
                #expect(algo.calculateDistance(SIMD2(1, 1), SIMD2(1, 1)) == 0.0)
            }

            /// `DistanceAlgorithm.manhattan(_: SIMD2<Double>)` (Double-specific overload) calculates
            /// the correct Manhattan distance as |dx| + |dy|.
            @Test func distanceAlgorithmManhattanSIMD2Double() {
                let algo = DistanceAlgorithm<SIMD2<Double>, Double>.manhattan { $0 }
                #expect(algo.calculateDistance(SIMD2(0, 0), SIMD2(3, 4)) == 7.0)
                #expect(algo.calculateDistance(SIMD2(1, 2), SIMD2(4, 6)) == 7.0)
            }

            /// `DistanceAlgorithm.euclidean(_: SIMD)` (generic SIMD overload) uses `squared().sum().squareRoot()`.
            @Test func distanceAlgorithmEuclideanGenericSIMD() {
                // Use SIMD4<Float> to exercise the generic overload (distinct from SIMD2<Double>)
                let algo = DistanceAlgorithm<SIMD4<Float>, Float>.euclidean { $0 }
                let a = SIMD4<Float>(1, 0, 0, 0)
                let b = SIMD4<Float>(0, 0, 0, 0)
                #expect(algo.calculateDistance(a, b) == 1.0, "unit vector has Euclidean distance 1 from origin")
            }

            /// The generic SIMD overload adds absolute differences, whichever point comes first.
            @Test func distanceAlgorithmManhattanGenericSIMD() {
                let algo = DistanceAlgorithm<SIMD2<Float>, Float>.manhattan { $0 }
                #expect(algo.calculateDistance(SIMD2(3, 4), SIMD2(0, 0)) == 7.0)
                #expect(algo.calculateDistance(SIMD2(0, 0), SIMD2(3, 4)) == 7.0)
                #expect(algo.calculateDistance(SIMD2(3, 0), SIMD2(0, 4)) == 7.0)
            }

            /// A* with `.manhattanDistance` heuristic finds the correct path.
            @Test func aStarManhattanDistanceHeuristic() {
                var graph = AdjacencyList()
                let a = graph.addVertex { $0.coordinates = SIMD2<Double>(0, 0) }
                let b = graph.addVertex { $0.coordinates = SIMD2<Double>(1, 0) }
                let c = graph.addVertex { $0.coordinates = SIMD2<Double>(0, 1) }
                let d = graph.addVertex { $0.coordinates = SIMD2<Double>(1, 1) }

                graph.addEdge(from: a, to: b) { $0.weight = 1 }
                graph.addEdge(from: b, to: d) { $0.weight = 1 }
                graph.addEdge(from: a, to: c) { $0.weight = 1 }
                graph.addEdge(from: c, to: d) { $0.weight = 5 }

                let path = graph.shortestPath(
                    from: a,
                    to: d,
                    using: .aStar(weight: .nonnegative(.property(\.weight)), heuristic: .manhattanDistance(of: \.coordinates))
                )
                #expect(path?.vertices == [a, b, d], "Manhattan heuristic prefers a→b→d (cost 2) over a→c→d (cost 6)")
            }
        }
    #endif  // canImport(simd)

    // MARK: - A* Result Context API Coverage
    // These tests do not require simd — they use a uniform heuristic (no coordinate math).

    struct AStarContextTests {

        /// `predecessor(in:)`, `predecessorEdge()`, `vertices(in:)`, `edges(in:)` and `path(in:)` are
        /// currentVertex-based convenience wrappers on `AStarVisits.Visit`. Only safe on non-source elements.
        @Test func aStarResultContextMethodsDuringIteration() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }

            var pathLengths: [Int] = []
            var edgeLengths: [Int] = []
            for result in AStarVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)), heuristic: .uniform(0), calculateTotalCost: +) {
                pathLengths.append(result.vertices(in: graph).count)
                edgeLengths.append(result.edges(in: graph).count)
                _ = result.path(in: graph)
                if result.currentVertex != a {
                    _ = result.predecessor(in: graph)
                    _ = result.predecessorEdge()
                }
            }

            // a: 1 vertex / 0 edges; b: 2 vertices / 1 edge; c: 3 vertices / 2 edges
            #expect(pathLengths == [1, 2, 3], "path vertex counts grow along the chain")
            #expect(edgeLengths == [0, 1, 2], "path edge counts grow along the chain")
        }

        /// `gScore(of:)` returns the g-score (cost from source) for a given vertex.
        /// `hasPath(to:)` returns true for reachable vertices, false for unreachable ones.
        /// `predecessor(of:in:)` returns the tree predecessor or nil for the source.
        @Test func aStarResultGScoreAndHasPath() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let isolated = graph.addVertex { $0.label = "X" }
            graph.addEdge(from: a, to: b) { $0.weight = 3.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 4.0 }

            let result = AStarVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)), heuristic: .uniform(0), calculateTotalCost: +)
                .reduce(into: nil) { $0 = $1 }

            #expect(result?.gScore(of: a) == .finite(0.0), "g-score of source is 0")
            #expect(result?.gScore(of: b) == .finite(3.0), "g-score of b is 3 (a→b weight)")
            #expect(result?.gScore(of: c) == .finite(7.0), "g-score of c is 7 (a→b→c total)")

            #expect(result?.hasPath(to: a) == true, "source is always reachable")
            #expect(result?.hasPath(to: b) == true, "b reachable via a→b")
            #expect(result?.hasPath(to: c) == true, "c reachable via a→b→c")
            #expect(result?.hasPath(to: isolated) == false, "isolated vertex is not reachable")

            #expect(result?.predecessor(of: a, in: graph) == nil, "source has no predecessor")
            #expect(result?.predecessor(of: b, in: graph) == a, "b's predecessor is a")
            #expect(result?.predecessor(of: c, in: graph) == b, "c's predecessor is b")
        }

        // MARK: - ShortestPathUntil API

        /// `AStar` conforms to `ShortestPathUntilAlgorithm` — the `until`-based
        /// search stops at the first vertex satisfying the condition, using A* to guide exploration.
        @Test func aStarShortestPathUntilCondition() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: d) { $0.weight = 1.0 }

            // Find first vertex whose label equals "C" — must stop at c via a→b→c (not continue to d)
            let path = graph.shortestPath(
                from: a,
                until: { graph[$0].label == "C" },
                using: .aStar(weight: .nonnegative(.property(\.weight)), heuristic: .uniform(0))
            )
            #expect(path != nil, "A* must find path to first vertex satisfying the condition")
            #expect(path?.destination == c, "the first vertex satisfying 'label == C' is c")
            #expect(path?.vertices.count == 3, "path a→b→c has 3 vertices")
        }

        /// `edgeNotRelaxed` fires when a neighbor already has a better gScore (path cost) from elsewhere.
        ///
        /// Graph: a→b (1), a→c (2), b→d (1), c→d (5).
        /// When c is processed, d already has gScore=2 via a→b→d. The c→d edge (cost 7) is worse, so it fires `edgeNotRelaxed`.
        @Test func aStarEdgeNotRelaxedFiredForSuboptimalEdge() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 2.0 }
            graph.addEdge(from: b, to: d) { $0.weight = 1.0 }  // short path: a→b→d cost 2
            graph.addEdge(from: c, to: d) { $0.weight = 5.0 }  // long path: a→c→d cost 7 — not relaxed

            var notRelaxedCount = 0
            AStarVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)), heuristic: .uniform(0), calculateTotalCost: +)
                .observing(AStar<AdjacencyList, Nonnegative<Double>, Double, Double>.EventCases.edgeNotRelaxed) { _ in
                    notRelaxedCount += 1
                }
                .forEach { _ in }

            #expect(notRelaxedCount >= 1, "c→d should not be relaxed because d already has gScore 2 via a→b→d")
        }

        /// `edgeNotRelaxed` must fire for edges to already-settled vertices regardless of
        /// the order vertices are dequeued from the priority queue.
        ///
        /// Graph: a→b (1), a→c (1), b→c (5).
        /// Both b and c settle at gScore=1 (via a). When b is processed, c already has
        /// gScore=1, so b→c (would cost 6) is not relaxed. Because `edgeNotRelaxed` must
        /// fire whether c is settled or merely has a better stored gScore, this test is
        /// order-independent: regardless of whether b or c is dequeued first, the
        /// b→c edge always fires `edgeNotRelaxed`.
        @Test func aStarEdgeNotRelaxedFiredEvenForSettledNeighbor() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 5.0 }  // b→c costs 6 total; c already at 1

            var notRelaxedCount = 0
            AStarVisits(on: graph, from: a, edgeWeight: .nonnegative(.property(\.weight)), heuristic: .uniform(0), calculateTotalCost: +)
                .observing(AStar<AdjacencyList, Nonnegative<Double>, Double, Double>.EventCases.edgeNotRelaxed) { _ in
                    notRelaxedCount += 1
                }
                .forEach { _ in }

            #expect(notRelaxedCount >= 1, "b→c must fire edgeNotRelaxed regardless of whether c was already dequeued")
        }
    }
#endif
