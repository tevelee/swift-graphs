#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @testable import Graphs
    import Testing

    struct VertexOrderingTests {

        @Test func smallestLastUpdatesEveryParallelIncidenceBeforeBreakingDegreeTies() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            for _ in 0 ..< 2 {
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: c, to: b)
            }
            typealias Strategy = SmallestLastVertexOrderingAlgorithm<AdjacencyList>
            var degrees: [Int] = []
            let strategy = Strategy().observing(Strategy.EventCases.degreeUpdated) { degrees.append($0.newDegree) }
            let order = graph.orderVertices(using: strategy)
            #expect(order.orderedVertices == [c, b, a])
            #expect(degrees == [3, 2, 1, 0])
        }

        @Test func smallestLastRemovesNewlyIsolatedVertex() {
            var graph = AdjacencyList()
            let v = (0 ..< 5).map { _ in graph.addVertex() }
            graph.addEdge(from: v[0], to: v[3])
            graph.addEdge(from: v[1], to: v[3])
            graph.addEdge(from: v[2], to: v[4])
            let removed = Array(graph.undirected().orderVertices().orderedVertices.reversed())
            // The documented vertex-order tie break removes 0 and 1 first, isolating 3.
            #expect(Array(removed.prefix(3)) == [v[0], v[1], v[3]])
        }

        struct Fixture: Sendable, CustomStringConvertible {
            let description: String
            let count: Int
            let edges: [(Int, Int)]
            let smallestLast: [Int]
            let reverseCuthillMcKee: [Int]

            static let examples: [Fixture] = [
                Fixture(description: "empty", count: 0, edges: [], smallestLast: [], reverseCuthillMcKee: []),
                Fixture(description: "singleton", count: 1, edges: [], smallestLast: [0], reverseCuthillMcKee: [0]),
                Fixture(description: "pair", count: 2, edges: [(0, 1)], smallestLast: [1, 0], reverseCuthillMcKee: [1, 0]),
                Fixture(
                    description: "disconnected pairs",
                    count: 4,
                    edges: [(0, 1), (2, 3)],
                    smallestLast: [3, 2, 1, 0],
                    reverseCuthillMcKee: [3, 2, 1, 0]
                ),
                Fixture(
                    description: "path",
                    count: 4,
                    edges: [(0, 1), (1, 2), (2, 3)],
                    smallestLast: [3, 2, 1, 0],
                    reverseCuthillMcKee: [3, 2, 1, 0]
                ),
                // Removing 2 makes 1 a leaf. It wins the tie with 3 in vertex order.
                // Reverse Cuthill-McKee follows the path from an end instead.
                Fixture(
                    description: "path with internal vertices first",
                    count: 4,
                    edges: [(0, 1), (1, 2), (0, 3)],
                    smallestLast: [3, 0, 1, 2],
                    reverseCuthillMcKee: [2, 1, 0, 3]
                ),
                Fixture(
                    description: "complete",
                    count: 4,
                    edges: [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)],
                    smallestLast: [3, 2, 1, 0],
                    reverseCuthillMcKee: [3, 2, 1, 0]
                ),
                Fixture(
                    description: "star",
                    count: 5,
                    edges: [(2, 0), (2, 1), (2, 3), (2, 4)],
                    smallestLast: [4, 2, 3, 1, 0],
                    reverseCuthillMcKee: [4, 3, 1, 2, 0]
                ),
                Fixture(
                    description: "complete bipartite",
                    count: 5,
                    edges: [(0, 1), (0, 4), (1, 2), (1, 3), (2, 4), (3, 4)],
                    smallestLast: [4, 3, 2, 1, 0],
                    reverseCuthillMcKee: [3, 2, 4, 1, 0]
                ),
            ]
        }

        enum Strategy: CaseIterable, Sendable {
            case smallestLast, reverseCuthillMcKee
        }

        @Test(arguments: Fixture.examples, Strategy.allCases)
        func orderingAndPositionsAreDeterministic(fixture: Fixture, strategy: Strategy) {
            var graph = AdjacencyList()
            let vertices = (0 ..< fixture.count).map { _ in graph.addVertex() }
            for (from, to) in fixture.edges {
                graph.addEdge(from: vertices[from], to: vertices[to])
                graph.addEdge(from: vertices[to], to: vertices[from])
            }

            func check(_ algorithm: some VertexOrderingAlgorithm<AdjacencyList>, expected: [Int]) {
                let order = expected.map { vertices[$0] }
                #expect(Set(order) == Set(vertices))
                #expect(order.count == vertices.count)
                for _ in 0 ..< 3 {
                    let result = graph.orderVertices(using: algorithm)
                    #expect(result.orderedVertices == order)
                    for (index, vertex) in order.enumerated() {
                        #expect(result.position(of: vertex) == index)
                        #expect(result.vertex(at: index) == vertex)
                    }
                }
            }

            switch strategy {
                case .smallestLast: check(SmallestLastVertexOrderingAlgorithm(), expected: fixture.smallestLast)
                case .reverseCuthillMcKee: check(ReverseCuthillMcKeeOrderingAlgorithm(), expected: fixture.reverseCuthillMcKee)
            }
        }

        /// Each component's search starts from a vertex of minimum degree, here an end of the path 1–0–2,
        /// so the ordering has bandwidth 1. Found by `reverseCuthillMcKeeSearchesFromMinimumDegreeVertices`.
        @Test func reverseCuthillMcKeeStartsFromAMinimumDegreeVertex() {
            var graph = AdjacencyList()
            let v = (0 ..< 3).map { _ in graph.addVertex() }
            for (a, b) in [(0, 1), (0, 2)] {
                graph.addEdge(from: v[a], to: v[b])
                graph.addEdge(from: v[b], to: v[a])
            }

            let ordering = graph.orderVertices(using: .reverseCuthillMcKee()).orderedVertices

            #expect(ordering == [v[2], v[0], v[1]])
        }

        /// Bandwidth does not depend on the direction of an edge. Searches that followed only outgoing edges
        /// started at each leaf of this tree in turn and returned an ordering of bandwidth 5.
        @Test func reverseCuthillMcKeeIgnoresEdgeDirection() {
            var tree = AdjacencyList()
            let v = (0 ..< 7).map { _ in tree.addVertex() }
            for child in 1 ..< 7 { tree.addEdge(from: v[(child - 1) / 2], to: v[child]) }

            let ordering = tree.orderVertices(using: .reverseCuthillMcKee())
            let bandwidth = tree.edges().map { edge in
                abs(ordering.vertexPositions[tree.source(of: edge)!]! - ordering.vertexPositions[tree.destination(of: edge)!]!)
            }.max()

            #expect(bandwidth == 2)
            #expect(ordering.orderedVertices == tree.reversed().orderVertices(using: .reverseCuthillMcKee()).orderedVertices)
            #expect(ordering.orderedVertices == tree.undirected().orderVertices(using: .reverseCuthillMcKee()).orderedVertices)
        }

        @Test func reverseCuthillMcKeeCountsNeighborsNotParallelEdgesOrLoops() {
            var path = AdjacencyList()
            let v = (0 ..< 3).map { _ in path.addVertex() }
            path.addEdge(from: v[0], to: v[1])
            path.addEdge(from: v[1], to: v[2])
            let simple = path.orderVertices(using: .reverseCuthillMcKee()).orderedVertices
            for _ in 0 ..< 2 { path.addEdge(from: v[0], to: v[1]) }
            for _ in 0 ..< 2 { path.addEdge(from: v[0], to: v[0]) }

            #expect(simple == [v[2], v[1], v[0]])
            #expect(path.orderVertices(using: .reverseCuthillMcKee()).orderedVertices == simple)
        }

        @Test func reverseCuthillMcKeeStopsAtTheFirstMinimumAndClearsQueuedVisits() {
            // 0 discovers 1 and then leaf 2. The search can stop with 1 still
            // queued, before discovering 3 or 4. The pair 5–6 was already ordered.
            let rows = [0 ..< 3, 3 ..< 5, 5 ..< 6, 6 ..< 7, 7 ..< 8, 8 ..< 9, 9 ..< 10]
            let neighbors = [1, 2, 3, 0, 4, 0, 0, 1, 6, 5]
            var visited = IndexedPropertyMap<Int, Int?>(count: rows.count, repeating: nil)
            visited[5] = 0
            visited[6] = 1
            var component = Array(repeating: -1, count: rows.count)
            let start = cuthillMcKeeStart(
                from: 0,
                rows: rows,
                neighbors: neighbors,
                minimumDegree: 1,
                visited: &visited,
                component: &component,
                cancellation: GraphCancellation(AdjacencyList.self)
            )
            #expect(start == 2)
            #expect(component == [0, 1, 2, -1, -1, -1, -1])
            #expect(visited[0] == nil)
            #expect(visited[1] == nil)
            #expect(visited[2] == nil)
            #expect(visited[5] == 0)
            #expect(visited[6] == 1)
        }

        @Test func reverseCuthillMcKeeOnlyReportsTheOrderingPassAcrossComponents() {
            var graph = KeyedGraph<Int, Void, Int>()
            for vertex in 0 ..< 8 { graph[vertex] = () }
            // The first component starts its exploration at 0. Both 3 and 4
            // have minimum degree, and the search reaches 3 first.
            for (a, b) in [(0, 1), (0, 2), (1, 3), (2, 4), (5, 5), (6, 7)] {
                graph.addEdge(from: a, to: b, value: 0)
            }
            var starts: [Int] = []
            var examined: [Int] = []
            let order = graph.orderVertices(
                using: .reverseCuthillMcKee().observing { event in
                    switch event {
                        case .componentStarted(let vertex): starts.append(vertex)
                        case .vertexExamined(let vertex): examined.append(vertex)
                        default: break
                    }
                }
            )

            #expect(starts == [3, 5, 6])
            #expect(examined == [3, 1, 0, 2, 4, 5, 6, 7])
            #expect(order.orderedVertices == Array(examined.reversed()))
        }

        /// Each search for a start read the whole star again and ordered a single leaf, so twice the leaves took
        /// four times the work.
        @Test func reverseCuthillMcKeeReadsEachEdgeAFixedNumberOfTimes() {
            func edgesRead(leaves: Int) -> Int {
                var star = AdjacencyList()
                let center = star.addVertex()
                for _ in 0 ..< leaves {
                    let leaf = star.addVertex()
                    star.addEdge(from: center, to: leaf)
                }
                var count = 0
                let counted = star.filterEdges { _ in
                    count += 1
                    return true
                }
                _ = counted.orderVertices(using: .reverseCuthillMcKee())
                return count
            }

            let small = edgesRead(leaves: 50)
            let large = edgesRead(leaves: 100)
            #expect(large == 2 * small)
        }

        /// A graph that stops listing edges partway, as after a cancellation, can show an edge at one end only.
        /// A search for a start could then return a vertex that was already ordered.
        @Test func reverseCuthillMcKeeOrdersEachVertexOnceWhenEdgesRunOut() {
            var ring = AdjacencyList()
            let v = (0 ..< 6).map { _ in ring.addVertex() }
            for i in v.indices { ring.addEdge(from: v[i], to: v[(i + 1) % 6]) }

            for limit in 0 ... 60 {
                var remaining = limit
                let cutShort = ring.filterEdges { _ in
                    remaining -= 1
                    return remaining >= 0
                }
                let ordering = ReverseCuthillMcKeeOrderingAlgorithm().orderVertices(in: cutShort)
                #expect(ordering.count == 6, "limit \(limit)")
                #expect(Set(ordering) == Set(v), "limit \(limit)")
            }
        }

        // MARK: - Multi-Backend Coverage

        @Test func orderingSpansAllVertices_allBackends() {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                let a = graph.addVertex { $0.label = "A" }
                let b = graph.addVertex { $0.label = "B" }
                let c = graph.addVertex { $0.label = "C" }
                let d = graph.addVertex { $0.label = "D" }
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
                graph.addEdge(from: b, to: c)
                graph.addEdge(from: c, to: b)
                graph.addEdge(from: c, to: d)
                graph.addEdge(from: d, to: c)

                let slOrder = graph.orderVertices(using: SmallestLastVertexOrderingAlgorithm())
                let rcmOrder = graph.orderVertices(using: ReverseCuthillMcKeeOrderingAlgorithm())

                #expect(slOrder.orderedVertices.count == 4, "[\(backend)] Smallest Last must order all 4 vertices")
                #expect(rcmOrder.orderedVertices.count == 4, "[\(backend)] RCM must order all 4 vertices")

                // Both orderings must contain exactly the same vertex set
                #expect(
                    Set(slOrder.orderedVertices) == Set([a, b, c, d]),
                    "[\(backend)] Smallest Last must span all vertices"
                )
                #expect(
                    Set(rcmOrder.orderedVertices) == Set([a, b, c, d]),
                    "[\(backend)] RCM must span all vertices"
                )
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                check(&g2, "CSR")
                var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Composition

        /// Verifies that Smallest Last observations both fire in lexical attachment order.
        @Test func smallestLastVertexComposedObservationsBothFireInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            var firstCount = 0
            var secondCount = 0
            var deliveryOrder: [Int] = []
            typealias Cases = SmallestLastVertexOrderingAlgorithm<AdjacencyList>.EventCases

            let algorithm = SmallestLastVertexOrderingAlgorithm<AdjacencyList>()
                .observing(Cases.vertexExamined) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.vertexRemoved) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.degreeUpdated) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.vertexExamined) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }
                .observing(Cases.vertexRemoved) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }
                .observing(Cases.degreeUpdated) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }

            _ = algorithm.orderVertices(in: graph, observation: nil)

            #expect(firstCount >= 1)
            #expect(firstCount == secondCount, "both observations must receive every selected event")
            #expect(deliveryOrder.count.isMultiple(of: 2))
            for index in stride(from: 0, to: deliveryOrder.count, by: 2) {
                #expect(deliveryOrder[index] == 1)
                #expect(deliveryOrder[index + 1] == 2)
            }
        }

        /// Verifies that Reverse Cuthill-McKee observations both fire in lexical attachment order.
        @Test func reverseCuthillMcKeeComposedObservationsBothFireInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)

            var firstCount = 0
            var secondCount = 0
            var deliveryOrder: [Int] = []
            typealias Cases = ReverseCuthillMcKeeOrderingAlgorithm<AdjacencyList>.EventCases

            let algorithm = ReverseCuthillMcKeeOrderingAlgorithm<AdjacencyList>()
                .observing(Cases.componentStarted) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.vertexExamined) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.vertexEnqueued) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.vertexDequeued) { _ in
                    firstCount += 1
                    deliveryOrder.append(1)
                }
                .observing(Cases.componentStarted) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }
                .observing(Cases.vertexExamined) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }
                .observing(Cases.vertexEnqueued) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }
                .observing(Cases.vertexDequeued) { _ in
                    secondCount += 1
                    deliveryOrder.append(2)
                }

            _ = algorithm.orderVertices(in: graph, observation: nil)

            #expect(firstCount >= 1)
            #expect(firstCount == secondCount, "both observations must receive every selected event")
            #expect(deliveryOrder.count.isMultiple(of: 2))
            for index in stride(from: 0, to: deliveryOrder.count, by: 2) {
                #expect(deliveryOrder[index] == 1)
                #expect(deliveryOrder[index + 1] == 2)
            }
        }
    }
#endif
