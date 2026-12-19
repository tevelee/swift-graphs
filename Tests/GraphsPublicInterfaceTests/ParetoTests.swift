#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    @Test func paretoRetainsDistinctLabelsThroughMerges() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 1, 2)
            (0, 1, 2)
            (0, 1, 3)
            (1, 1, 0)
            (1, 2, 4)
            (0, 2, 9)
        }
        let fare = CostDefinition<WeightedGraph<Int, UInt>, UInt>.edge { edge in
            let rates: [UInt: UInt] = [1: 5, 2: 2, 3: 3, 4: 1, 9: 1]
            return rates[graph[edge]] ?? 0
        }
        let paths = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: .value, fare))
        var events: [Int] = []
        let iterator = paths.observing(.vertexExamined) { events.append($0) }.makeIterator()
        #expect(events.isEmpty)
        #expect(iterator.next()?.costs == [5, 6])
        #expect(events.filter { $0 == 2 }.count == 1)
        #expect(iterator.next()?.costs == [6, 3])
        #expect(iterator.next()?.path.vertices == [0, 2])
        #expect(iterator.next() == nil)
        #expect(paths.map(\.costs) == [[5, 6], [6, 3], [9, 1]])
        #expect(
            graph.paretoPaths(from: 0, to: 0, using: .multiObjectiveDijkstra(minimizing: .value, fare, .value)).map(\.costs) == [
                Array(repeating: UInt.zero, count: 3)
            ]
        )
        #expect(Array(graph.paretoPaths(from: 2, to: 0, using: .multiObjectiveDijkstra(minimizing: .value, fare))).isEmpty)
    }

    @Test func paretoSkipsUnrepresentableCosts() {
        let graph = WeightedGraph<Int, UInt8> {
            (0, 1, 255)
            (1, 2, 1)
        }
        let paths = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: .value, .value))
        #expect(Array(paths).isEmpty)
    }

    private final class SinglePassRoutes: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let edges = [(0, 1), (0, 1), (1, 2)]
        var opened: [Int] = []

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            defer { opened.append(vertex) }
            guard !opened.contains(vertex) else { return AnyIterator { nil } }
            return AnyIterator(edges.indices.filter { edges[$0].0 == vertex }.makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { edges.filter { $0.0 == vertex }.count }
        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }
    }

    @Test func paretoReplaysEdgesOnlyWhenTheNextLabelExpands() {
        let graph = SinglePassRoutes()
        var priced: [Int] = []
        let time = CostDefinition<SinglePassRoutes, UInt>.edge { edge in
            priced.append(edge)
            return edge == 1 ? 3 : 1
        }
        let fare = CostDefinition<SinglePassRoutes, UInt>.edge { $0 == 0 ? 3 : 1 }
        var events: [Int] = []
        let routes = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: time, fare))
            .observing(.vertexExamined) { events.append($0) }
        let iterator = routes.makeIterator()
        #expect(graph.opened.isEmpty)
        let fast = iterator.next()
        #expect(fast?.costs == [2, 4])
        #expect(fast?.path.edges == [0, 2])
        #expect(events == [0, 1, 2])
        #expect(priced == [0, 1, 2])
        let cheap = iterator.next()
        #expect(cheap?.costs == [4, 2])
        #expect(cheap?.path.edges == [1, 2])
        #expect(iterator.next() == nil)
        #expect(events == [0, 1, 2, 1, 2])
        #expect(priced == [0, 1, 2, 2])
        #expect(graph.opened == [0, 1])
    }

    @Test func paretoReplayStopsBetweenObjectives() async {
        await Task {
            let input = SinglePassRoutes()
            let completed: Void? = try? input.withTaskCancellation { graph in
                typealias View = CancellableGraphView<SinglePassRoutes>
                var priced: [Int] = []
                var fares: [Int] = []
                let time = CostDefinition<View, UInt>.edge { edge in
                    if edge == 2 && priced.contains(edge) { withUnsafeCurrentTask { $0?.cancel() } }
                    priced.append(edge)
                    return edge == 1 ? 3 : 1
                }
                let fare = CostDefinition<View, UInt>.edge { edge in
                    fares.append(edge)
                    return edge == 0 ? 3 : 1
                }
                let routes = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: time, fare))
                #expect(routes.map(\.costs) == [[2, 4]])
                #expect(priced == [0, 1, 2, 2])
                #expect(fares == [0, 1, 2])
            }
            #expect(completed == nil)
            #expect(input.opened == [0, 1])
        }.value
    }
#endif
