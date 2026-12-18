#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct DijkstraLabelReadsTests {
        private final class Distances: MutablePropertyMap {
            var values: [Int: UInt] = [:]
            var reads: [Int] = []
            var cancelOnRead: UInt?

            subscript(vertex: Int) -> UInt? {
                get {
                    reads.append(vertex)
                    if let cancelOnRead, values[vertex] == cancelOnRead { withUnsafeCurrentTask { $0?.cancel() } }
                    return values[vertex]
                }
                set { values[vertex] = newValue }
            }
        }

        @Test func cancellationWhileCheckingAPoppedLabelClearsIt() async {
            struct ParallelRoads: IncidenceGraph {
                typealias VertexDescriptor = Int
                typealias EdgeDescriptor = Int
                func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [4, 1] : [] }
                func source(of edge: Int) -> Int? { 0 }
                func destination(of edge: Int) -> Int? { 1 }
            }

            await Task {
                let completed = try? ParallelRoads().withTaskCancellation { graph in
                    var distances = Distances()
                    distances.cancelOnRead = 1
                    var visits: [Int] = []
                    let complete = graph.shortestDistances(
                        from: 0,
                        storingIn: &distances,
                        using: .dijkstra(weight: .edge { UInt($0) }).observing(.vertexExamined) { visits.append($0) }
                    )
                    #expect(!complete)
                    #expect(visits == [0])
                    #expect(distances.values == [0: 0])
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func equalOffersDoNotForceAnotherReadAtSettlement() {
            let input = WeightedGraph<Int, UInt> {
                (0, 1, 0)
                (0, 2, 1)
                (0, 2, 1)
                (1, 2, 1)
                (1, 1, 0)
                (2, 3, 5)
            }
            var distances = Distances()
            var visits: [Int] = []
            let complete = input.shortestDistances(
                from: 0,
                storingIn: &distances,
                using: .dijkstra(weight: .value).observing(.vertexExamined) { visits.append($0) }
            )
            #expect(complete)
            #expect(visits == [0, 1, 2, 3])
            #expect(distances.values == [0: 0, 1: 0, 2: 1, 3: 6])
            #expect(distances.reads.count <= input.edgeCount)
        }

        @Test func cheaperOffersSkipStaleEntriesBeforeTheNextSettlement() {
            let input = WeightedGraph<Int, UInt> {
                (0, 1, 9)
                (0, 1, 7)
                (0, 2, 1)
                (2, 1, 2)
                (1, 3, 10)
                (3, 4, 1)
            }
            for budget in 0 ... 6 {
                var distances = Distances()
                var visits: [Int] = []
                let complete = input.shortestDistances(
                    from: 0,
                    storingIn: &distances,
                    using: .dijkstra(weight: .value).stoppingAfterExpanding(budget).observing(.vertexExamined) { visits.append($0) }
                )
                let order = [0, 2, 1, 3, 4]
                let costs: [Int: UInt] = [0: 0, 2: 1, 1: 3, 3: 13, 4: 14]
                #expect(complete == (budget >= order.count))
                #expect(visits == Array(order.prefix(budget)))
                #expect(distances.values == costs.filter { visits.contains($0.key) })
                if complete {
                    // Both superseded labels for 1 leave the heap before 3.
                    // Only the incoming edges need to read these last two vertices.
                    #expect(distances.reads.filter { $0 >= 3 } == [3, 4])
                }
            }
        }
    }
#endif
