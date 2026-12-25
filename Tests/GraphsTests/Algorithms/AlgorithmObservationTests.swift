import Testing

@testable import Graphs

struct AlgorithmObservationTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedSearchOnlyInstallsRequestedObservers() {
            let graph = InlineGraph(edges: [(0, 1)])
            let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.unit
            let dijkstra = Dijkstra(weight: weight)
            let uniform = dijkstra.skippingSettledDestinations()
            let aStar = AStar(weight: weight, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
            let dial = graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
            #expect(dial.makeIterator().observation == nil)
            let visits = graph.search(from: 0, using: dijkstra)
            #expect(visits.makeIterator().observation == nil)
            #expect(graph.search(from: 0, using: uniform).makeIterator().base.observation == nil)
            #expect(graph.search(from: 0, using: aStar).makeIterator().observation == nil)
            var seen: [Int] = []
            _ = Array(visits.observing(.vertexExamined) { seen.append($0) })
            #expect(seen == [0, 1])
        }
    #endif

    @Test func selectedBreadthFirstSearchEvent() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "A" }
        let b = graph.addVertex { $0.label = "B" }
        let c = graph.addVertex { $0.label = "C" }
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        var examined: [AdjacencyList.VertexDescriptor] = []
        let result = graph.traverse(
            from: a,
            using: BreadthFirstSearch<AdjacencyList>()
                .observing(.vertexExamined) {
                    examined.append($0)
                }
        )

        #expect(result.vertices == [a, b, c])
        #expect(examined == result.vertices)
    }

    @Test func observationsRunInAttachmentOrder() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        graph.addEdge(from: a, to: b)

        var calls: [Int] = []
        _ = graph.traverse(
            from: a,
            using: BreadthFirstSearch<AdjacencyList>()
                .observing(.vertexExamined) { _ in
                    calls.append(1)
                }
                .observing(.vertexExamined) { _ in
                    calls.append(2)
                }
        )

        #expect(calls == [1, 2, 1, 2])
    }

    @Test func observationDoesNotChangeTraversalResult() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        let baseline = graph.traverse(from: a, using: .bfs())
        let observed = graph.traverse(
            from: a,
            using: BreadthFirstSearch<AdjacencyList>().observing { _ in }
        )

        #expect(observed.vertices == baseline.vertices)
        #expect(observed.edges == baseline.edges)
    }

    @Test func traversalPoliciesShortCircuitInAttachmentOrder() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: c)

        var firstPolicyCalls = 0
        var secondPolicyCalls = 0
        let result = graph.traverse(
            from: a,
            using: BreadthFirstSearch<AdjacencyList>()
                .allowingTraversal { candidate in
                    firstPolicyCalls += 1
                    return candidate.to != b
                }
                .allowingTraversal { _ in
                    secondPolicyCalls += 1
                    return true
                }
        )

        #expect(result.vertices == [a, c])
        #expect(firstPolicyCalls == 2)
        #expect(secondPolicyCalls == 1)
    }

    @Test func sourceDiscoveryPrecedesExamination() {
        var graph = AdjacencyList()
        let source = graph.addVertex()
        var events: [String] = []

        BreadthFirstSearchVisits(on: graph, from: source)
            .observing { event in
                switch event {
                    case .vertexDiscovered(let vertex) where vertex == source:
                        events.append("discovered")
                    case .vertexExamined(let vertex) where vertex == source:
                        events.append("examined")
                    default:
                        break
                }
            }
            .forEach { _ in }

        #expect(events == ["discovered", "examined"])
    }

    @Test func lazySequenceEmitsOnlyWhileConsumed() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)

        var examined: [AdjacencyList.VertexDescriptor] = []
        let search = BreadthFirstSearchVisits(on: graph, from: a)
            .observing(.vertexExamined) {
                examined.append($0)
            }

        var iterator = search.makeIterator()
        #expect(iterator.next()?.currentVertex == a)
        #expect(examined == [a])
    }

    @Test func eachIteratorStartsIndependentAlgorithmState() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        graph.addEdge(from: a, to: b)

        var examined: [AdjacencyList.VertexDescriptor] = []
        let search = BreadthFirstSearchVisits(on: graph, from: a)
            .observing(.vertexExamined) {
                examined.append($0)
            }

        var first = search.makeIterator()
        var second = search.makeIterator()
        #expect(first.next()?.currentVertex == a)
        #expect(second.next()?.currentVertex == a)
        #expect(examined == [a, a])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func selectedDijkstraEventFlowsThroughOneShotAdapter() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }

            var examined: [AdjacencyList.VertexDescriptor] = []
            let path = graph.shortestPath(
                from: a,
                to: c,
                using: Dijkstra<AdjacencyList, Nonnegative<Double>>(weight: .nonnegative(.property(\.weight)))
                    .observing(.vertexExamined) {
                        examined.append($0)
                    }
            )

            #expect(path?.vertices == [a, b, c])
            #expect(examined.starts(with: [a, b]))
        }
    #endif
}
