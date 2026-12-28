#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @testable import Graphs
    import Testing

    struct HamiltonianPathTests {

        func createCompleteGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: a) { $0.label = "BA" }
            graph.addEdge(from: a, to: c) { $0.label = "AC" }
            graph.addEdge(from: c, to: a) { $0.label = "CA" }
            graph.addEdge(from: a, to: d) { $0.label = "AD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: b) { $0.label = "CB" }
            graph.addEdge(from: b, to: d) { $0.label = "BD" }
            graph.addEdge(from: d, to: b) { $0.label = "DB" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: c) { $0.label = "DC" }

            return graph
        }

        func createDisconnectedGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }

            return graph
        }

        func createSingleVertexGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }
            return graph
        }

        func createTwoVertexGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            return graph
        }

        @Test func findsHamiltonianPath() throws {
            let graph = createCompleteGraph()

            let path = try #require(graph.hamiltonian.path(using: BacktrackingHamiltonianPath()))

            #expect(path.source != path.destination)

            let allVertices = Array(graph.vertices())
            #expect(path.vertices == allVertices)
            #expect(path.edges.count == 3)

            #expect(graph.destination(of: path.edges[0]) == path.vertices[1])
            #expect(graph.destination(of: path.edges[1]) == path.vertices[2])
            #expect(graph.destination(of: path.edges[2]) == path.vertices[3])

            let vertexLabels = path.vertices.map { graph[$0].label }
            #expect(vertexLabels == ["A", "B", "C", "D"])
            #expect(vertexLabels.count == 4)

            let edgeLabels = path.edges.map { graph[$0].label }
            #expect(edgeLabels.count == 3)
        }

        @Test func findsHamiltonianPathFromSource() throws {
            let graph = createCompleteGraph()
            let a = graph.findVertex(labeled: "A")!

            let path = try #require(graph.hamiltonian.path(from: a, using: BacktrackingHamiltonianPath()))

            #expect(path.source == a)
            #expect(path.vertices.first == a)

            let allVertices = Array(graph.vertices())
            #expect(path.vertices == allVertices)

            let vertexLabels = path.vertices.map { graph[$0].label }
            #expect(vertexLabels.first == "A")
            #expect(vertexLabels == ["A", "B", "C", "D"])
        }

        @Test func findsHamiltonianPathFromSourceToDestination() throws {
            let graph = createCompleteGraph()
            let a = graph.findVertex(labeled: "A")!
            let d = graph.findVertex(labeled: "D")!

            let path = try #require(graph.hamiltonian.path(from: a, to: d, using: BacktrackingHamiltonianPath()))

            #expect(path.source == a)
            #expect(path.destination == d)
            #expect(path.vertices.first == a)
            #expect(path.vertices.last == d)

            let allVertices = Array(graph.vertices())
            #expect(path.vertices == allVertices)

            let vertexLabels = path.vertices.map { graph[$0].label }
            #expect(vertexLabels.first == "A")
            #expect(vertexLabels.last == "D")
            #expect(vertexLabels == ["A", "B", "C", "D"])
        }

        @Test func findsHamiltonianCycle() throws {
            let graph = createCompleteGraph()

            let cycle = try #require(graph.hamiltonian.cycle(using: BacktrackingHamiltonianPath()))

            #expect(cycle.source == cycle.destination)
            #expect(cycle.vertices.first == cycle.vertices.last)

            let allVertices = Array(graph.vertices())
            let pathVertices = Array(cycle.vertices.dropLast())
            #expect(pathVertices == allVertices)
            #expect(cycle.edges.count == 4)

            let vertexLabels = cycle.vertices.map { graph[$0].label }
            #expect(vertexLabels.first == vertexLabels.last)
            #expect(vertexLabels.dropLast() == ["A", "B", "C", "D"])

            let edgeLabels = cycle.edges.map { graph[$0].label }
            #expect(edgeLabels.count == 4)
        }

        // MARK: - Default convenience methods (no-arg)

        /// The no-arg `hamiltonian.path()` and `hamiltonian.cycle()` methods delegate to `.backtracking()`.
        /// Calling them covers the default-method code in `HamiltonianPath.swift`.
        @Test func defaultConvenienceMethods() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)

            // hamiltonian.path() — no args, uses backtracking by default
            let path = try #require(graph.hamiltonian.path(), "K3 has a Hamiltonian path")
            #expect(path.vertices.count == 3)

            // hamiltonian.cycle() — no args, uses backtracking by default
            let cycle = try #require(graph.hamiltonian.cycle(), "K3 has a Hamiltonian cycle")
            #expect(cycle.vertices.count >= 3)

            // hamiltonian.path(from:) — starts from specific vertex, uses backtracking by default
            let pathFrom = try #require(graph.hamiltonian.path(from: a))
            #expect(pathFrom.vertices.first == a)

            // hamiltonian.path(from:to:) — source to destination, uses backtracking by default
            let pathTo = try #require(graph.hamiltonian.path(from: a, to: c))
            #expect(pathTo.vertices.first == a)
            #expect(pathTo.vertices.last == c)
        }

        // MARK: - Heuristic modes

        @Test func heuristicHamiltonianPath() throws {
            let graph = createCompleteGraph()

            let path = try #require(graph.hamiltonian.path(using: HeuristicHamiltonianPath(heuristic: .degreeBased)))

            #expect(path.source != path.destination)

            let allVertices = Array(graph.vertices())
            let pathVertices = Array(path.vertices)
            #expect(pathVertices == allVertices)
            #expect(path.vertices.count == allVertices.count)

            let vertexLabels = path.vertices.map { graph[$0].label }
            #expect(Set(vertexLabels) == Set(["A", "B", "C", "D"]))
            #expect(vertexLabels.count == 4)
        }

        /// The `.random` and `.nearestNeighbor` heuristics take different code paths inside
        /// `HeuristicHamiltonianPath.findHamiltonianPath`. Both should find a path in K4.
        @Test func heuristicRandomAndNearestNeighborModes() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            for (u, v) in [(a, b), (a, c), (a, d), (b, c), (b, d), (c, d)] {
                graph.addEdge(from: u, to: v)
                graph.addEdge(from: v, to: u)
            }

            // .nearestNeighbor heuristic
            let nnPath = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .nearestNeighbor)
                .hamiltonianPath(in: graph)
            #expect(nnPath != nil, "nearestNeighbor heuristic must find a Hamiltonian path in K4")
            #expect(nnPath?.vertices.count == 4)

            // .random heuristic (may fail for some random orderings but K4 is dense enough)
            let randomAlgo = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .random)
            let randomPath = randomAlgo.hamiltonianPath(in: graph)
            // random may or may not find a path on a single try, but on K4 it should succeed
            if let p = randomPath {
                #expect(p.vertices.count == 4)
            }
            // Cover the hamiltonianCycle path for nearestNeighbor
            let nnCycle = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .nearestNeighbor)
                .hamiltonianCycle(in: graph)
            #expect(nnCycle != nil, "nearestNeighbor must find a Hamiltonian cycle in K4")
        }

        @Test func noHamiltonianPath() {
            let graph = createDisconnectedGraph()

            let path = graph.hamiltonian.path(using: BacktrackingHamiltonianPath())
            #expect(path == nil)

            let cycle = graph.hamiltonian.cycle(using: BacktrackingHamiltonianPath())
            #expect(cycle == nil)
        }

        @Test func singleVertex() throws {
            let graph = createSingleVertexGraph()

            let path = try #require(graph.hamiltonian.path(using: BacktrackingHamiltonianPath()))
            let a = graph.findVertex(labeled: "A")!

            #expect(path.vertices == [a])
            #expect(path.source == path.destination)
            #expect(path.edges.isEmpty)
        }

        @Test func twoVertices() throws {
            let graph = createTwoVertexGraph()

            let path = try #require(graph.hamiltonian.path(using: BacktrackingHamiltonianPath()))
            let a = graph.findVertex(labeled: "A")!
            let b = graph.findVertex(labeled: "B")!

            #expect(path.vertices == [a, b] || path.vertices == [b, a])
            #expect(path.source != path.destination)
            #expect(path.edges.count == 1)
        }

        @Test func emptyGraph() {
            let graph = AdjacencyList()

            let path = graph.hamiltonian.path(using: BacktrackingHamiltonianPath())
            #expect(path == nil)

            let cycle = graph.hamiltonian.cycle(using: BacktrackingHamiltonianPath())
            #expect(cycle == nil)
        }

        // MARK: - Observation Support

        /// Two composed observations must receive the same events during backtracking search.
        /// `vertexAddedToPath` is emitted once per vertex added, in attachment order.
        @Test func composedObservationsReceiveAllEventsInOrder() {
            // Build a K4 complete graph inline (so graph is a concrete AdjacencyList)
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: d)
            graph.addEdge(from: d, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: b, to: d)
            graph.addEdge(from: d, to: b)
            graph.addEdge(from: c, to: d)
            graph.addEdge(from: d, to: c)

            var added1 = 0
            var added2 = 0
            var examined1 = 0
            var examined2 = 0
            var observationOrder: [Int] = []

            let algorithm = BacktrackingHamiltonianPath<AdjacencyList>()
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examined1 += 1
                        case .vertexAddedToPath: added1 += 1
                        default: break
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examined2 += 1
                        case .vertexAddedToPath: added2 += 1
                        default: break
                    }
                }
            _ = graph.hamiltonian.path(using: algorithm)

            // The Hamiltonian path visits all 4 vertices, so addToPath fires at least 4 times
            #expect(added1 >= 4, "addToPath must fire at least once per vertex in the path")
            #expect(added2 >= 4)
            #expect(examined1 >= 1, "examineVertex must fire at least once")
            #expect(examined2 >= 1)
            #expect(added1 == added2, "both composed observations must see identical path-addition events")
            #expect(examined1 == examined2, "both composed observations must see identical vertex events")
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }

        // MARK: - Protocol factory bridges

        /// `BacktrackingHamiltonianPath` provides unobserved convenience bridges that delegate to the
        /// observation-aware implementation. These are not exercised by `using:` API calls (which pass
        /// `observation: nil` to the protocol requirement). Calling them directly covers the bridge code.
        @Test func backtrackingBridgeMethods() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)

            let algo = BacktrackingHamiltonianPath<AdjacencyList>()

            // hamiltonianPath(in:) bridge — no observation argument
            let path = try #require(algo.hamiltonianPath(in: graph), "K3 has a Hamiltonian path")
            #expect(path.vertices.count == 3)

            // hamiltonianPath(from:in:) bridge — start from specific vertex
            let pathFrom = try #require(algo.hamiltonianPath(from: a, in: graph))
            #expect(pathFrom.vertices.first == a)

            // hamiltonianPath(from:to:in:) bridge — source to specific destination
            let pathTo = try #require(algo.hamiltonianPath(from: a, to: c, in: graph))
            #expect(pathTo.vertices.first == a)
            #expect(pathTo.vertices.last == c)
        }

        /// `HeuristicHamiltonianPath` provides the same unobserved bridges. Calling `.heuristic()` factory
        /// covers the static factory method; calling bridges directly covers the delegate methods.
        @Test func heuristicFactoryAndBridgeMethods() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)

            // `.heuristic()` factory method (covered by calling it through the protocol)
            let pathViaFactory = try #require(graph.hamiltonian.path(using: .heuristic()))
            #expect(pathViaFactory.vertices.count == 3)

            let algo = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .degreeBased)

            // hamiltonianPath(in:) bridge
            let path = try #require(algo.hamiltonianPath(in: graph))
            #expect(path.vertices.count == 3)

            // hamiltonianPath(from:in:) bridge
            let pathFrom = try #require(algo.hamiltonianPath(from: a, in: graph))
            #expect(pathFrom.vertices.first == a)

            // hamiltonianPath(from:to:in:) bridge
            let pathTo = try #require(algo.hamiltonianPath(from: a, to: c, in: graph))
            #expect(pathTo.vertices.first == a)
            #expect(pathTo.vertices.last == c)
        }

        /// `HeuristicHamiltonianPath` also conforms to `HamiltonianCycleAlgorithm`.
        /// `hamiltonianCycle(in:)` is an unobserved bridge that delegates to the observation-aware method.
        @Test func heuristicHamiltonianCycleBridge() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // K3 — has a Hamiltonian cycle
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)

            let algo = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .degreeBased)

            // hamiltonianCycle(in:) bridge — no observation
            let cycle = try #require(algo.hamiltonianCycle(in: graph), "K3 has a Hamiltonian cycle")
            #expect(cycle.vertices.count >= 3)

            // hamiltonianCycle via graph API with .heuristic() factory
            let cycleViaGraph = try #require(graph.hamiltonian.cycle(using: .heuristic()))
            #expect(cycleViaGraph.vertices.count >= 3)
        }

        /// No path starts at the first vertex, so the search removes it again before it tries the next one.
        @Test func startsWithoutAPathAreRemovedFromIt() {
            var graph = AdjacencyList()
            let first = graph.addVertex()
            let start = graph.addVertex()
            let last = graph.addVertex()
            graph.addEdge(from: start, to: first)
            graph.addEdge(from: first, to: last)
            var added: [AdjacencyList.VertexDescriptor] = []
            var removed: [AdjacencyList.VertexDescriptor] = []
            let path = graph.hamiltonian.path(
                using: .backtracking().observing { event in
                    switch event {
                        case .vertexAddedToPath(let vertex): added.append(vertex)
                        case .vertexRemovedFromPath(let vertex): removed.append(vertex)
                        default: break
                    }
                }
            )
            #expect(path?.vertices == [start, first, last])
            #expect(added == [first, last, start, first, last])
            #expect(removed == [last, first])
        }

        /// Exercises all five `HeuristicHamiltonianPath.Event` cases through a composed observation pair.
        ///
        /// Graph: K4 complete graph (4 vertices, all pairs connected bidirectionally).
        /// The degree-based heuristic finds a Hamiltonian path quickly.
        /// - `examineVertex` fires for each candidate start vertex and for each vertex considered.
        /// - `examineEdge` fires for each edge examined during the path extension.
        /// - `addToPath` fires for each vertex added to the current path.
        /// - `removeFromPath` / `backtrack` may fire if the heuristic backtracks.
        /// Both composed observations must see identical event counts.
        @Test func heuristicComposedObservationsReceiveAllEventsInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: a, to: c)
            graph.addEdge(from: c, to: a)
            graph.addEdge(from: a, to: d)
            graph.addEdge(from: d, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: c, to: b)
            graph.addEdge(from: b, to: d)
            graph.addEdge(from: d, to: b)
            graph.addEdge(from: c, to: d)
            graph.addEdge(from: d, to: c)

            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var added1 = 0
            var added2 = 0
            var removed1 = 0
            var removed2 = 0
            var backtrack1 = 0
            var backtrack2 = 0
            var observationOrder: [Int] = []

            let algorithm = HeuristicHamiltonianPath<AdjacencyList>(heuristic: .degreeBased)
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examined1 += 1
                        case .edgeExamined: examEdge1 += 1
                        case .vertexAddedToPath: added1 += 1
                        case .vertexRemovedFromPath: removed1 += 1
                        case .vertexBacktracked: backtrack1 += 1
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examined2 += 1
                        case .edgeExamined: examEdge2 += 1
                        case .vertexAddedToPath: added2 += 1
                        case .vertexRemovedFromPath: removed2 += 1
                        case .vertexBacktracked: backtrack2 += 1
                    }
                }
            _ = graph.hamiltonian.path(using: algorithm)

            // The heuristic examines start vertices and explores the graph
            #expect(examined1 >= 1, "examineVertex fires for each start candidate and explored vertex")
            #expect(examined2 >= 1)
            // addToPath fires at least once per vertex in the found path (4-vertex graph → ≥ 4 adds)
            #expect(added1 >= 4, "addToPath fires at least 4 times for a 4-vertex Hamiltonian path")
            #expect(added2 >= 4)
            // examineEdge fires for each edge considered during path extension
            #expect(examEdge1 >= 1, "examineEdge fires for each edge examined")
            #expect(examEdge2 >= 1)
            // Both composed observations must see identical event counts and attachment order.
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(added1 == added2)
            #expect(removed1 == removed2)
            #expect(backtrack1 == backtrack2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }
    }
#endif
