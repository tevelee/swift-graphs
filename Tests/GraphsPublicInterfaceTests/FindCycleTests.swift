#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct FindCycleTests {
        @Test func cycleClosesAndLeavesOutOtherVertices() throws {
            let graph = InlineGraph(edges: [("U", "X"), ("X", "Y"), ("Y", "Z"), ("Z", "W"), ("Z", "X")])
            let cycle = try #require(graph.findCycle())

            #expect(cycle.vertices == ["X", "Y", "Z", "X"])
            #expect(cycle.edges.map(\.destination) == ["Y", "Z", "X"])
            #expect(cycle.source == "X")
            #expect(cycle.destination == "X")
        }

        @Test func longCycleOmitsTheEdgeEnteringItsFirstVertex() throws {
            var arcs = (0 ..< 1_024).map { ($0, $0 + 1) }
            arcs.append((1_024, 256))
            let cycle = try #require(InlineGraph(edges: arcs).findCycle())
            #expect(cycle.vertices == Array(256 ... 1_024) + [256])
            #expect(cycle.edges.map(\.source) == Array(256 ... 1_024))
            #expect(cycle.edges.map(\.destination) == Array(cycle.vertices.dropFirst()))
        }

        @Test func aLoopIsACycleOfOneEdge() throws {
            let graph = InlineGraph(edges: [("a", "b"), ("b", "b")])
            let cycle = try #require(graph.findCycle())
            #expect(cycle.vertices == ["b", "b"])
            #expect(cycle.edges.count == 1)
        }

        @Test func anUndirectedEdgeIsNotACycleButParallelEdgesAre() throws {
            var roads = AdjacencyList()
            let a = roads.addVertex()
            let b = roads.addVertex()
            roads.addEdge(from: a, to: b)
            #expect(roads.undirected().findCycle() == nil)

            roads.addEdge(from: a, to: b)
            #expect(roads.findCycle() == nil)
            let cycle = try #require(roads.undirected().findCycle())
            #expect(cycle.vertices == [a, b, a])
            #expect(Set(cycle.edges.map(\.base)).count == 2)
        }

        /// Covers every directed graph on three vertices, including loops.
        @Test func everySmallGraphHasAFindableCycleExactlyWhenItIsCyclic() {
            for graph in smallDirectedGraphs(vertexCount: 3) {
                guard let cycle = graph.findCycle() else {
                    #expect(!graph.isCyclic(), "missed a cycle in \(graph.edges())")
                    continue
                }
                let steps = zip(cycle.vertices, cycle.vertices.dropFirst())
                let connected = zip(steps, cycle.edges).allSatisfy { step, edge in step == (edge.source, edge.destination) }
                let closed = cycle.vertices.first == cycle.vertices.last && cycle.vertices.count == cycle.edges.count + 1
                let simple = Set(cycle.vertices).count == cycle.edges.count && !cycle.edges.isEmpty
                #expect(connected && closed && simple, "invalid cycle \(cycle.vertices) in \(graph.edges())")
            }
        }
    }
#endif
