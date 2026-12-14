import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func reverseCuthillMcKeeKeepsWeakNeighborTiesAndComponentEvents() {
        let graph = WeightedGraph<Int, Int>(vertices: Array(0 ... 5)) {
            (0, 1, 1)
            (0, 3, 1)
            (0, 2, 1)
            (0, 2, 1)
            (2, 2, 1)
            (4, 3, 1)
        }
        var starts: [Int] = []
        var enqueued: [Int] = []
        var examined: [Int] = []
        let order = graph.orderVertices(
            using: .reverseCuthillMcKee().observing { event in
                switch event {
                    case .componentStarted(let vertex): starts.append(vertex)
                    case .vertexEnqueued(let vertex, _): enqueued.append(vertex)
                    case .vertexExamined(let vertex): examined.append(vertex)
                    default: break
                }
            }
        )
        #expect(starts == [1, 5])
        #expect(enqueued == [0, 2, 3, 4])
        #expect(examined == [1, 0, 2, 3, 4, 5])
        #expect(order.orderedVertices == Array(examined.reversed()))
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
