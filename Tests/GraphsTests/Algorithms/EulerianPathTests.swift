#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @testable import Graphs
    import Testing

    struct EulerianPathTests {

        func createEulerianPathGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }
            graph.addEdge(from: a, to: c) { $0.label = "AC" }

            return graph
        }

        func createEulerianCycleGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }

            return graph
        }

        func createNoEulerianPathGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }
            graph.addEdge(from: a, to: c) { $0.label = "AC" }
            graph.addEdge(from: b, to: d) { $0.label = "BD" }

            return graph
        }

        func createSingleVertexGraph() -> AdjacencyList {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }
            return graph
        }

        @Test func detectsEulerianPath() {
            let graph = createEulerianPathGraph()

            #expect(graph.eulerian.hasPath())
            #expect(!graph.eulerian.hasCycle())
        }

        @Test func detectsEulerianCycle() {
            let graph = createEulerianCycleGraph()

            #expect(graph.eulerian.hasPath())
            #expect(graph.eulerian.hasCycle())
        }

        @Test func findsEulerianPath() throws {
            let graph = createEulerianPathGraph()

            let path = try #require(graph.eulerian.path(using: Hierholzer()))

            #expect(path.source != path.destination)
            #expect(path.edges.count == 5)
            #expect(graph.destination(of: path.edges[0]) == path.vertices[1])
            #expect(graph.destination(of: path.edges[1]) == path.vertices[2])
            #expect(graph.destination(of: path.edges[2]) == path.vertices[3])
            #expect(graph.destination(of: path.edges[3]) == path.vertices[4])
            #expect(graph.destination(of: path.edges[4]) == path.vertices[5])

            let vertexLabels = path.vertices.map { graph[$0].label }
            #expect(vertexLabels == ["A", "B", "C", "D", "A", "C"])

            let edgeLabels = path.edges.map { graph[$0].label }
            #expect(edgeLabels == ["AB", "BC", "CD", "DA", "AC"])
        }

        @Test func findsEulerianCycle() throws {
            let graph = createEulerianCycleGraph()

            let cycle = try #require(graph.eulerian.cycle(using: Hierholzer()))

            #expect(cycle.source == cycle.destination)
            #expect(cycle.vertices.first == cycle.vertices.last)
            #expect(cycle.edges.count == 4)

            #expect(graph.destination(of: cycle.edges[0]) == cycle.vertices[1])
            #expect(graph.destination(of: cycle.edges[1]) == cycle.vertices[2])
            #expect(graph.destination(of: cycle.edges[2]) == cycle.vertices[3])
            #expect(graph.destination(of: cycle.edges[3]) == cycle.vertices[4])

            let vertexLabels = cycle.vertices.map { graph[$0].label }
            #expect(vertexLabels == ["A", "B", "C", "D", "A"])

            let edgeLabels = cycle.edges.map { graph[$0].label }
            #expect(edgeLabels == ["AB", "BC", "CD", "DA"])
        }

        @Test func noEulerianPath() {
            let graph = createNoEulerianPathGraph()

            #expect(!graph.eulerian.hasPath())
            #expect(!graph.eulerian.hasCycle())

            let path = graph.eulerian.path(using: Hierholzer())
            #expect(path == nil)
        }

        @Test func singleVertex() throws {
            let graph = createSingleVertexGraph()

            #expect(graph.eulerian.hasPath())
            #expect(graph.eulerian.hasCycle())

            let path = try #require(graph.eulerian.path(using: Hierholzer()))

            let a = graph.findVertex(labeled: "A")!
            #expect(path.vertices == [a])
            #expect(path.edges.isEmpty)
            #expect(path.source == path.destination)
        }

        @Test func emptyGraph() {
            let graph = AdjacencyList()

            #expect(!graph.eulerian.hasPath())
            #expect(!graph.eulerian.hasCycle())

            let path = graph.eulerian.path(using: Hierholzer())
            #expect(path == nil)
        }

        @Test func sinkFirstAndIsolatesDoNotChangeTheTrail() throws {
            var graph = AdjacencyList()
            _ = graph.addVertex()
            let sink = graph.addVertex()
            let source = graph.addVertex()
            let inserted = graph.addEdge(from: source, to: sink)
            let edge = try #require(inserted)

            #expect(graph.eulerian.hasPath())
            var discoveries: [AdjacencyList.VertexDescriptor] = []
            let algorithm = TraversalBasedConnectedProperty<AdjacencyList, BreadthFirstSearch<AdjacencyList>>.bfs()
                .observing { if case .vertexDiscovered(let vertex) = $0 { discoveries.append(vertex) } }
            #expect(graph.eulerian.hasPath(using: algorithm))
            #expect(discoveries == [source, sink])
            #expect(!graph.eulerian.hasCycle())
            let path = try #require(graph.eulerian.path())
            #expect(path.vertices == [source, sink])
            #expect(path.edges == [edge])
            #expect(graph.eulerian.cycle() == nil)
        }

        @Test func disconnectedBalancedRegionsCannotProducePartialTrails() {
            var graph = AdjacencyList()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            for (a, b) in [(0, 1), (1, 0), (2, 3), (3, 2)] {
                graph.addEdge(from: v[a], to: v[b])
            }
            #expect(!graph.eulerian.hasPath())
            #expect(!graph.eulerian.hasCycle(using: .bfs()))
            #expect(graph.eulerian.path() == nil)
            #expect(graph.eulerian.cycle() == nil)
        }

        @Test func parallelEdgesAndLoopsKeepTheirIdentityInBothDirections() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: b)
            let path = try #require(graph.eulerian.path())
            #expect(path.source == a && path.destination == b)
            #expect(path.edges.count == graph.edgeCount)
            #expect(Set(path.edges) == Set(graph.edges()))
            for (i, edge) in path.edges.enumerated() {
                #expect(graph.source(of: edge) == path.vertices[i])
                #expect(graph.destination(of: edge) == path.vertices[i + 1])
            }

            let view = graph.undirected()
            #expect(view.eulerian.hasPath(using: .dfs()))
            #expect(!view.eulerian.hasCycle())
            let undirectedPath = try #require(view.eulerian.path())
            #expect(undirectedPath.edges.count == graph.edgeCount)
            #expect(Set(undirectedPath.edges.map(\.base)) == Set(graph.edges()))
            for (i, edge) in undirectedPath.edges.enumerated() {
                #expect(view.source(of: edge) == undirectedPath.vertices[i])
                #expect(view.destination(of: edge) == undirectedPath.vertices[i + 1])
            }
        }

        @Test func transposeOfUndirectedCycleConsumesEachStoredEdgeOnce() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: a, to: a)
            let view = graph.undirected().reversed()
            let cycle = try #require(view.eulerian.cycle())
            #expect(cycle.source == cycle.destination)
            #expect(cycle.edges.count == graph.edgeCount)
            #expect(Set(cycle.edges.map(\.base)) == Set(graph.edges()))
            for (i, edge) in cycle.edges.enumerated() {
                #expect(view.source(of: edge) == cycle.vertices[i])
                #expect(view.destination(of: edge) == cycle.vertices[i + 1])
            }
        }

        @Test func nonemptyEdgelessGraphHasTrivialTrailAtFirstVertex() throws {
            var graph = AdjacencyList()
            let first = graph.addVertex()
            _ = graph.addVertex()
            #expect(graph.eulerian.hasPath(using: .dfs()))
            #expect(graph.eulerian.hasCycle())
            let cycle = try #require(graph.eulerian.cycle())
            #expect(cycle.vertices == [first])
            #expect(cycle.edges.isEmpty)
        }

        @Test func directedBalanceRejectsTwoParallelOutgoingEdges() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let sink = graph.addVertex()
            graph.addEdge(from: source, to: sink)
            graph.addEdge(from: source, to: sink)
            #expect(!graph.eulerian.hasPath())
            #expect(!graph.eulerian.hasCycle())
            #expect(graph.eulerian.path() == nil)
            let undirected = graph.undirected()
            #expect(undirected.eulerian.hasCycle())
            #expect(undirected.eulerian.cycle()?.edges.count == 2)
        }

        @Test func threeVertexDirectedGraphsMatchEdgeWalks() {
            let arcs = [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]
            for mask in 0 ..< (1 << arcs.count) {
                var graph = AdjacencyList()
                let vertices = (0 ..< 3).map { _ in graph.addVertex() }
                for (i, arc) in arcs.enumerated() where mask & (1 << i) != 0 {
                    graph.addEdge(from: vertices[arc.0], to: vertices[arc.1])
                }

                func coversAllEdges(from start: Int, at current: Int, remaining: Int, closed: Bool) -> Bool {
                    if remaining == 0 { return !closed || start == current }
                    return arcs.enumerated().contains { index, arc in
                        arc.0 == current && remaining & (1 << index) != 0
                            && coversAllEdges(from: start, at: arc.1, remaining: remaining ^ (1 << index), closed: closed)
                    }
                }

                for closed in [false, true] {
                    let expected = vertices.indices.contains { coversAllEdges(from: $0, at: $0, remaining: mask, closed: closed) }
                    let actual = closed ? graph.eulerian.cycle() : graph.eulerian.path()
                    #expect((closed ? graph.eulerian.hasCycle() : graph.eulerian.hasPath()) == expected)
                    #expect((actual != nil) == expected)
                    if let actual {
                        #expect(actual.edges.count == graph.edgeCount)
                        #expect(Set(actual.edges) == Set(graph.edges()))
                        for (i, edge) in actual.edges.enumerated() {
                            #expect(graph.source(of: edge) == actual.vertices[i])
                            #expect(graph.destination(of: edge) == actual.vertices[i + 1])
                        }
                    }
                }
            }
        }

        // MARK: - Observation Support

        /// Two observations must each receive the same edge-added events —
        /// one per edge in the Eulerian cycle, and a vertex-examined event at least once.
        @Test func composedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }
            // Eulerian cycle a→b→c→d→a (each vertex has in-degree == out-degree == 1)
            graph.addEdge(from: a, to: b) { $0.label = "AB" }
            graph.addEdge(from: b, to: c) { $0.label = "BC" }
            graph.addEdge(from: c, to: d) { $0.label = "CD" }
            graph.addEdge(from: d, to: a) { $0.label = "DA" }

            var edgesAdded1 = 0
            var edgesAdded2 = 0
            var examined1 = 0
            var examined2 = 0

            let observed = Hierholzer<AdjacencyList>()
                .observing(Hierholzer<AdjacencyList>.EventCases.edgeAddedToPath) { _ in edgesAdded1 += 1 }
                .observing(Hierholzer<AdjacencyList>.EventCases.vertexExamined) { _ in examined1 += 1 }
                .observing(Hierholzer<AdjacencyList>.EventCases.edgeAddedToPath) { _ in edgesAdded2 += 1 }
                .observing(Hierholzer<AdjacencyList>.EventCases.vertexExamined) { _ in examined2 += 1 }
            _ = graph.eulerian.cycle(using: observed)

            #expect(edgesAdded1 == 4, "addEdgeToPath must fire once per edge in the 4-cycle")
            #expect(edgesAdded2 == 4)
            #expect(examined1 >= 1, "examineVertex must fire at least once")
            #expect(examined2 >= 1)
            #expect(edgesAdded1 == edgesAdded2, "both observations must see identical edge-added events")
            #expect(examined1 == examined2, "both observations must see identical vertex-examined events")
        }
    }
#endif
