import Graphs
import Testing

struct DistanceProjectionTests {
    private typealias Line = InlineGraph<Int, SimpleEdge<Int>>

    private struct Output: MutablePropertyMap {
        var entries: [Int: Int] = [:]
        let cancelAfter: Int

        subscript(vertex: Int) -> Int? {
            get { entries[vertex] }
            set {
                entries[vertex] = newValue
                if entries.count == cancelAfter { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
    }

    @Test(arguments: [1, 2, 4])
    func cancellingAWriteStopsTheProjection(after limit: Int) async {
        await Task {
            let graph = Line(edges: [(0, 1), (1, 2), (2, 3)])
            var output = Output(cancelAfter: limit)
            let result = try? graph.withTaskCancellation { view in
                let search = BreadthFirstSearch<CancellableGraphView<Line>>().distancesOnly()
                let complete = view.shortestDistances(from: 0, storingIn: &output, using: search)
                #expect(!complete)
                return complete
            }
            #expect(result == nil)
            #expect(output.entries.count == limit)
            #expect(output.entries.allSatisfy { $0.key == $0.value })

            let plain = graph.shortestDistances(from: 0, using: BreadthFirstSearch<Line>().distancesOnly())
            #expect(plain == [0: 0, 1: 1, 2: 2, 3: 3])
        }.value
    }

    @Test func interruptionDuringSearchSkipsProjection() async {
        await Task {
            let graph = Line(edges: [(0, 1), (1, 2), (2, 3)])
            var output = Output(cancelAfter: 10)
            let result = try? graph.withTaskCancellation { view in
                let search = BreadthFirstSearch<CancellableGraphView<Line>>().distancesOnly().observing(.vertexExamined) { vertex in
                    if vertex == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                return view.shortestDistances(from: 0, storingIn: &output, using: search)
            }
            #expect(result == nil)
            #expect(output.entries.isEmpty)
        }.value
    }
}
