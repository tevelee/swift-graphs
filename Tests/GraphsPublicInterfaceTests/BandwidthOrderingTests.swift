import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func reverseCuthillMcKeeSelectsTheStartBeforeSortingNeighborsByDegree() {
        // From 0, the search sees 1 before 2 and reaches leaf 3 first.
        // Sorting by degree during that search would reach leaf 5 first.
        let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4, 5, 6]) {
            (0, 1, 1)
            (0, 2, 1)
            (1, 0, 1)
            (1, 3, 1)
            (1, 4, 1)
            (2, 5, 1)
            (1, 6, 1)
        }
        var starts: [Int] = []
        var enqueued: [Int] = []
        let order = graph.orderVertices(
            using: .reverseCuthillMcKee().observing { event in
                switch event {
                    case .componentStarted(let vertex): starts.append(vertex)
                    case .vertexEnqueued(let vertex, _): enqueued.append(vertex)
                    default: break
                }
            }
        )
        #expect(starts == [3])
        #expect(enqueued == [1, 4, 6, 0, 2, 5])
        #expect(order.orderedVertices == [5, 2, 0, 6, 4, 1, 3])
    }

    @Test func reverseCuthillMcKeeKeepsWeakNeighborTiesAndComponentEvents() {
        let graph = WeightedGraph<Int, Int>(vertices: [40, 20, 90, 30, 70, 80]) {
            (40, 20, 1)
            (40, 30, 1)
            (40, 90, 1)
            (40, 90, 1)
            (90, 90, 1)
            (70, 30, 1)
        }
        var starts: [Int] = []
        var enqueued: [Int] = []
        var degrees: [Int] = []
        var examined: [Int] = []
        let order = graph.orderVertices(
            using: .reverseCuthillMcKee().observing { event in
                switch event {
                    case .componentStarted(let vertex): starts.append(vertex)
                    case .vertexEnqueued(let vertex, let degree):
                        enqueued.append(vertex)
                        degrees.append(degree)
                    case .vertexExamined(let vertex): examined.append(vertex)
                    default: break
                }
            }
        )
        #expect(starts == [20, 80])
        #expect(enqueued == [40, 90, 30, 70])
        #expect(degrees == [3, 1, 2, 1])
        #expect(examined == [20, 40, 90, 30, 70, 80])
        #expect(order.orderedVertices == Array(examined.reversed()))
    }

    @Test func reverseCuthillMcKeeBreaksDegreeTiesWithSuccessorsBeforeUnseenPredecessors() {
        let graph = WeightedGraph<Int, Int>(vertices: [40, 90, 10, 20, 30, 70]) {
            (40, 90, 1)
            (10, 90, 1)
            (90, 90, 1)
            (90, 70, 1)
            (90, 30, 1)
            (90, 70, 1)
            (30, 90, 1)
            (20, 90, 1)
            (10, 90, 1)
        }
        let order = graph.orderVertices(using: .reverseCuthillMcKee())
        #expect(order.orderedVertices == [20, 10, 30, 70, 90, 40])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func reverseCuthillMcKeeStopsWhenCancelledDuringOrdering() async {
        let count = await Task {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (1, 2, 1)
                (3, 4, 1)
            }
            var examined = 0
            _ = try? graph.withTaskCancellation { view in
                view.orderVertices(
                    using: .reverseCuthillMcKee().observing(.vertexExamined) { _ in
                        examined += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                )
            }
            return examined
        }.value
        #expect(count == 1)
    }
#endif
