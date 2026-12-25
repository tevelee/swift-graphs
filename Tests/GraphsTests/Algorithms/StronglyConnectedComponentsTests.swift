#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @testable import Graphs
    import Testing

    struct StronglyConnectedComponentsTests {

        @Test func bothPartitionsMatchMutualReachabilityForEveryThreeVertexDigraph() {
            for mask in 0 ..< 512 {
                var arcs: [(Int, Int)] = []
                for bit in 0 ..< 9 where mask & (1 << bit) != 0 {
                    arcs.append((bit / 3, bit % 3))
                }
                checkPartitions(count: 3, arcs: arcs, name: "arc mask \(mask)")
            }
        }

        @Test func strongComponentsAcrossOneWayBridgesAndIsolates() {
            checkPartitions(count: 0, arcs: [], name: "empty")
            checkPartitions(count: 4, arcs: [(0, 1), (1, 2), (2, 0)], name: "cycle and isolate")
            checkPartitions(
                count: 6,
                arcs: [(0, 1), (1, 0), (2, 3), (3, 4), (4, 2), (0, 2), (2, 5)],
                name: "two cycles followed by a sink"
            )
            checkPartitions(
                count: 4,
                arcs: [(0, 2), (2, 0), (1, 3), (3, 1), (2, 3), (2, 3)],
                name: "interleaved pairs with parallel bridges"
            )
        }

        private func checkPartitions(count: Int, arcs: [(Int, Int)], name: String) {
            // Derive mutual reachability from the input arcs, independently of
            // each backend's edge listing and either algorithm's component IDs.
            let indices = 0 ..< count
            var reachable = indices.map { source in indices.map { $0 == source } }
            for (from, to) in arcs { reachable[from][to] = true }
            for via in indices {
                for source in indices where reachable[source][via] {
                    for target in indices where reachable[via][target] {
                        reachable[source][target] = true
                    }
                }
            }

            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                let vertices = indices.map { _ in graph.addVertex() }
                for (from, to) in arcs {
                    graph.addEdge(from: vertices[from], to: vertices[to])
                }
                let expected = vertices.indices.map { source in
                    Set(indices.filter { reachable[source][$0] && reachable[$0][source] }.map { vertices[$0] })
                }
                let groups = Set(expected)

                func verify(_ result: StronglyConnectedComponentsResult<G.VertexDescriptor>, _ strategy: String) {
                    let context = "\(name), \(backend), \(strategy)"
                    let actual = Set(result.components.map { Set($0) })
                    #expect(actual == groups, "\(context)")
                    #expect(result.componentCount == groups.count, "\(context)")
                    #expect(result.components.joined().count == count, "\(context)")
                    for (index, group) in result.components.enumerated() {
                        for vertex in group {
                            #expect(result.componentIndex(for: vertex) == index, "\(context)")
                            #expect(result.component(containing: vertex) == group, "\(context)")
                        }
                    }
                    for source in indices {
                        for target in indices {
                            let same = result.areInSameComponent(vertices[source], vertices[target])
                            #expect(same == expected[source].contains(vertices[target]), "\(context), pair \(source), \(target)")
                        }
                    }
                }

                verify(graph.stronglyConnectedComponents(using: .tarjan()), "tarjan()")
                verify(graph.stronglyConnectedComponents(using: .kosaraju()), "kosaraju()")
            }

            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = AdjacencyList.CSR.Indexed()
                check(&g2, "CSR")
                var g3 = AdjacencyList.COO.Indexed()
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Support

        /// Exercises all seven Tarjan events through two composed observation groups.
        ///
        /// Graph: a→c, c→d, d→c, a→b, b→c — three SCCs: {c,d}, {b}, {a}.
        /// - `vertexDiscovered` fires for each of the 4 vertices.
        /// - `edgeExamined` fires for each of the 5 edges.
        /// - `backEdgeEncountered` fires for d→c (c is a DFS ancestor of d still on the stack).
        /// - `crossEdgeEncountered` fires for b→c (c's SCC is already complete when b is processed).
        /// - `vertexFinished` fires for each of the 4 vertices.
        /// - `componentStarted` fires once per SCC (3 times).
        /// - `componentFinished` fires once per SCC (3 times).
        @Test func tarjanComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            // c↔d form one SCC; b and a are isolated SCCs; b→c and a→b are cross/tree edges
            graph.addEdge(from: a, to: c)  // tree edge into c's SCC
            graph.addEdge(from: c, to: d)  // within the c↔d SCC
            graph.addEdge(from: d, to: c)  // back edge (creates c↔d cycle)
            graph.addEdge(from: a, to: b)  // tree edge into b
            graph.addEdge(from: b, to: c)  // cross edge (c's SCC already done)

            var discovered1 = 0
            var discovered2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var back1 = 0
            var back2 = 0
            var cross1 = 0
            var cross2 = 0
            var finished1 = 0
            var finished2 = 0
            var started1 = 0
            var started2 = 0
            var completed1 = 0
            var completed2 = 0

            typealias Cases = TarjanStronglyConnectedComponents<AdjacencyList>.EventCases
            let observed = TarjanStronglyConnectedComponents<AdjacencyList>()
                .observing(Cases.vertexDiscovered) { _ in discovered1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.backEdgeEncountered) { _ in back1 += 1 }
                .observing(Cases.crossEdgeEncountered) { _ in cross1 += 1 }
                .observing(Cases.vertexFinished) { _ in finished1 += 1 }
                .observing(Cases.componentStarted) { _ in started1 += 1 }
                .observing(Cases.componentFinished) { _ in completed1 += 1 }
                .observing(Cases.vertexDiscovered) { _ in discovered2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.backEdgeEncountered) { _ in back2 += 1 }
                .observing(Cases.crossEdgeEncountered) { _ in cross2 += 1 }
                .observing(Cases.vertexFinished) { _ in finished2 += 1 }
                .observing(Cases.componentStarted) { _ in started2 += 1 }
                .observing(Cases.componentFinished) { _ in completed2 += 1 }
            _ = graph.stronglyConnectedComponents(using: observed)

            #expect(discovered1 == 4, "vertexDiscovered fires for all 4 vertices")
            #expect(discovered2 == 4)
            #expect(examEdge1 == 5, "edgeExamined fires for all 5 edges")
            #expect(examEdge2 == 5)
            #expect(back1 >= 1, "d→c is a back edge within the c↔d cycle")
            #expect(back2 >= 1)
            #expect(cross1 >= 1, "b→c is a cross edge (c already in finished SCC)")
            #expect(cross2 >= 1)
            #expect(finished1 == 4, "vertexFinished fires for all 4 vertices")
            #expect(finished2 == 4)
            #expect(started1 == 3, "componentStarted fires once per SCC: {c,d}, {b}, {a}")
            #expect(started2 == 3)
            #expect(completed1 == 3, "componentFinished fires once per SCC")
            #expect(completed2 == 3)
            // Both composed observation groups must see identical event counts.
            #expect(discovered1 == discovered2)
            #expect(examEdge1 == examEdge2)
            #expect(back1 == back2)
            #expect(cross1 == cross2)
            #expect(finished1 == finished2)
            #expect(started1 == started2)
            #expect(completed1 == completed2)
        }

        /// Exercises all five Kosaraju events through two composed observation groups.
        ///
        /// Graph: a→b→c→a (one 3-vertex SCC).
        /// - `vertexDiscovered` fires once per vertex per DFS pass (3 vertices × 2 passes = 6).
        /// - `edgeExamined` fires for each edge traversal across both passes.
        /// - `vertexFinished` fires for each vertex in each DFS pass.
        /// - `componentStarted` fires once (one SCC).
        /// - `componentFinished` fires once (one SCC).
        @Test func kosarajuComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: a)  // cycle: one SCC {a,b,c}

            var discovered1 = 0
            var discovered2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var finished1 = 0
            var finished2 = 0
            var started1 = 0
            var started2 = 0
            var completed1 = 0
            var completed2 = 0

            typealias Cases = Kosaraju<AdjacencyList>.EventCases
            let observed = Kosaraju<AdjacencyList>()
                .observing(Cases.vertexDiscovered) { _ in discovered1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.vertexFinished) { _ in finished1 += 1 }
                .observing(Cases.componentStarted) { _ in started1 += 1 }
                .observing(Cases.componentFinished) { _ in completed1 += 1 }
                .observing(Cases.vertexDiscovered) { _ in discovered2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.vertexFinished) { _ in finished2 += 1 }
                .observing(Cases.componentStarted) { _ in started2 += 1 }
                .observing(Cases.componentFinished) { _ in completed2 += 1 }
            _ = graph.stronglyConnectedComponents(using: observed)

            // Kosaraju resets vertex colors between its two DFS passes, so vertexDiscovered
            // fires once per vertex in pass 1 and once more per vertex in pass 2 → 3+3=6
            #expect(discovered1 == 6, "vertexDiscovered fires 3 times per DFS pass × 2 passes")
            #expect(discovered2 == 6)
            #expect(examEdge1 >= 3, "edgeExamined fires for at least all 3 edges")
            #expect(examEdge2 >= 3)
            #expect(finished1 >= 3, "vertexFinished fires for all vertices in DFS pass")
            #expect(finished2 >= 3)
            #expect(started1 == 1, "componentStarted fires once for the single SCC {a,b,c}")
            #expect(started2 == 1)
            #expect(completed1 == 1, "componentFinished fires once for the single SCC")
            #expect(completed2 == 1)
            // Both composed observation groups must see identical event counts.
            #expect(discovered1 == discovered2)
            #expect(examEdge1 == examEdge2)
            #expect(finished1 == finished2)
            #expect(started1 == started2)
            #expect(completed1 == completed2)
        }

        // MARK: - Result API Coverage

        /// `stronglyConnectedComponents()` no-argument convenience uses Kosaraju by default.
        @Test func noArgConvenienceUsesDefaultAlgorithm() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let result = graph.stronglyConnectedComponents()  // exercises the no-arg default
            #expect(result.componentCount == 1, "a and b form one mutual SCC")
            #expect(result.areInSameComponent(a, b))
        }

        /// A graph that lists only outgoing edges has a default too, and finds the same components.
        @Test func oneWayGraphsNeedNoStrategy() {
            let streets = InlineGraph(vertices: ["Island"], edges: [("A", "B"), ("B", "C"), ("C", "A"), ("C", "D")])
            let result = streets.stronglyConnectedComponents()

            #expect(result.componentCount == 3)
            #expect(result.areInSameComponent("A", "C"))
            #expect(!result.areInSameComponent("C", "D"))
            #expect(result == streets.indexingIncomingEdges().stronglyConnectedComponents(using: .tarjan()))
        }

        /// Both defaults find the same components. Tarjan lists a component after those it leads to, Kosaraju before them.
        @Test func defaultsListTheSameComponentsInOppositeOrders() {
            var generator = SystemRandomNumberGenerator()
            for _ in 0 ..< 100 {
                let pairs = (0 ..< 25).map { _ in (Int.random(in: 0 ..< 20, using: &generator), Int.random(in: 0 ..< 20, using: &generator)) }
                let graph = InlineGraph(edges: pairs)
                let oneWay = graph.stronglyConnectedComponents()
                let indexed = graph.indexingIncomingEdges().stronglyConnectedComponents()

                #expect(Set(oneWay.components.map(Set.init)) == Set(indexed.components.map(Set.init)))
                for (source, destination) in pairs {
                    let after = oneWay.vertexToComponent[source]! >= oneWay.vertexToComponent[destination]!
                    let before = indexed.vertexToComponent[source]! <= indexed.vertexToComponent[destination]!
                    #expect(after && before, "\(pairs)")
                }
            }
        }

        // MARK: - Result API guard-failure branches and conformances

        /// `component(containing:)` returns `nil` when the vertex is not in the result.
        /// `areInSameComponent` returns `false` when one vertex has no recorded component.
        @Test func resultAPIGuardFailureBranches() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let result = graph.stronglyConnectedComponents(using: .tarjan())

            // Add a third vertex to the ORIGINAL graph after computing the SCC —
            // its id (2) is not in the result which only knows about vertices 0 and 1.
            let x = graph.addVertex()  // id=2, added after SCC was computed

            // component(containing:) guard-failure → nil
            #expect(
                result.component(containing: x) == nil,
                "vertex not in the SCC result must return nil from component(containing:)"
            )

            // areInSameComponent guard-failure → false
            #expect(
                !result.areInSameComponent(a, x),
                "unknown vertex must return false from areInSameComponent"
            )
        }

        /// `StronglyConnectedComponentsResult` has `Equatable` and `Hashable` conformances.
        /// Using `==` and storing in a `Set` exercises those code paths.
        @Test func resultEquatableAndHashable() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let r1 = graph.stronglyConnectedComponents(using: .tarjan())
            let r2 = graph.stronglyConnectedComponents(using: .tarjan())

            // Equatable: same graph, same algorithm → equal results
            #expect(r1 == r2, "identical SCC results must be equal")

            // Hashable: can be stored in a Set
            let set: Set = [r1, r2]
            #expect(set.count == 1, "two equal SCC results hash to the same bucket")
        }

        @Test func kosarajuExaminesEachEdgeOncePerPassAcrossOverlappingRoots() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 16).map { _ in graph.addVertex() }
            for index in 1 ..< vertices.count {
                graph.addEdge(from: vertices[index], to: vertices[index - 1])
            }
            var examinations: [AdjacencyList.EdgeDescriptor: Int] = [:]
            let algorithm = KosarajuRun(on: graph)
            let partition = algorithm.stronglyConnectedComponents(
                observation: .init { event in
                    if case .edgeExamined(let edge) = event { examinations[edge, default: 0] += 1 }
                }
            )
            #expect(partition.componentCount == vertices.count)
            #expect(examinations.count == graph.edgeCount)
            #expect(examinations.values.allSatisfy { $0 == 2 })
        }
    }
#endif
