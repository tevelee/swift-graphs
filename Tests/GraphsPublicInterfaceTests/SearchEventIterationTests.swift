#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SearchEventIterationTests {
        private final class Input: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var opened: [Int] = []
            var read: [Int] = []
            var weighed: [Int] = []

            func outgoingEdges(of vertex: Int) -> some Collection<Int> {
                opened.append(vertex)
                return (vertex == 0 ? [1, 2] : []).lazy.map { edge in
                    self.read.append(edge)
                    return edge
                }
            }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge }
            func cost(_ edge: Int) -> UInt {
                weighed.append(edge)
                return UInt(edge)
            }
        }

        @Test func stopsBetweenExaminingAnEdgeAndReadingItsCost() {
            let graph = Input()
            let events = graph.search(from: 0, using: .dijkstra(weight: .edge(graph.cost))).events()
            var iterator = events.makeIterator()
            #expect(graph.opened.isEmpty)
            guard case .vertexExamined(0)? = iterator.next() else {
                Issue.record("Expected source")
                return
            }
            #expect(graph.opened.isEmpty)
            guard case .edgeExamined(1)? = iterator.next() else {
                Issue.record("Expected first edge")
                return
            }
            #expect(graph.read == [1])
            #expect(graph.weighed.isEmpty)
            guard case .edgeRelaxed(let update)? = iterator.next() else {
                Issue.record("Expected improvement")
                return
            }
            #expect(update.newCost == 1)
            #expect(graph.read == [1] && graph.weighed == [1])
            guard case .edgeExamined(2)? = iterator.next() else {
                Issue.record("Expected second edge")
                return
            }
            #expect(graph.weighed == [1])
            #expect(Array(events.map { _ in 1 }.prefix(1)) == [1])
            #expect(graph.opened == [0])
        }

        @Test func cancellationBetweenRequestsLeavesPendingWeightUnread() async {
            await Task {
                let graph = Input()
                let result = try? graph.withTaskCancellation { view in
                    var iterator = view.search(from: 0, using: .dijkstra(weight: .edge(graph.cost))).events().makeIterator()
                    _ = iterator.next()
                    _ = iterator.next()
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                    return true
                }
                #expect(result == nil)
                #expect(graph.read == [1] && graph.weighed.isEmpty)
            }.value
        }

        @Test func observersAndEventsAgree() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 0, 0), (0, 1, 5), (0, 2, 1), (2, 1, 1), (1, 0, 3)])
            func check<S: EventIterableSearch>(_ search: S) {
                var expected: [String] = []
                for _ in search.observing({ expected.append(String(describing: $0)) }) {}
                var seen: [String] = []
                let events = search.observing { seen.append(String(describing: $0)) }.events()
                var iterator = events.makeIterator()
                #expect(seen.isEmpty)
                var actual: [String] = []
                while let event = iterator.next() {
                    actual.append(String(describing: event))
                    #expect(seen == actual)
                }
                #expect(actual == expected)
                #expect(iterator.next() == nil)
                #expect(Array(events.map { String(describing: $0) }) == expected)
            }
            check(graph.search(from: 0, using: .dijkstra()))
            check(graph.search(from: 0, using: .uniformCostSearch()))
            check(graph.search(from: 0, using: .dijkstra().stoppingAfterExpanding(1)))
            check(graph.search(from: 0, using: .dijkstra().stoppingAfterExpanding(0)))
        }
    }
#endif
