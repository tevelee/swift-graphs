import Graphs
import Testing

struct ColoringAdapterTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        var listings = 0
        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? [0, 1, 2] : []
        }
        func outgoingEdges(of vertex: Int) -> [Int] { [] }
        func source(of edge: Int) -> Int? { nil }
        func destination(of edge: Int) -> Int? { nil }
    }

    // A client strategy implementing only the result-producing requirement.
    private struct Paint<G: IncidenceGraph & VertexListGraph>: ColoringAlgorithm where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Color = String
        typealias Event = Int

        func coloring(in graph: G, observation: AlgorithmObservation<Int>?) -> GraphColoring<Int, String> {
            var colors: [Int: String] = [:]
            for vertex in graph.vertices() {
                colors[vertex] = vertex == 1 ? "blue" : "red"
            }
            observation?.receive(colors.count)
            return GraphColoring(vertexColors: colors, isProper: true)
        }
    }

    private struct PartialPaint: ColoringAlgorithm {
        typealias Graph = Input
        typealias Color = String
        typealias Event = Never

        func coloring(in graph: Input, observation: AlgorithmObservation<Never>?) -> GraphColoring<Int, String> {
            GraphColoring(vertexColors: [0: "red", 2: "red"], vertices: graph.vertices(), isProper: false)
        }
    }

    @Test func clearsStaleColorsOnlyForListedUncoloredVertices() {
        let input = Input()
        var writes: [Int] = []
        var output = IndexedPropertyMap<Int, String?>(count: 4, repeating: "old") { vertex in
            writes.append(vertex)
            return vertex
        }
        let summary = PartialPaint().coloring(in: input, storingIn: &output, observation: nil)

        #expect(input.listings == 1)
        #expect(writes == [0, 1, 2])
        #expect(!summary.isProper && summary.colorCount == 1)
        #expect((0 ..< 4).map { output[$0] } == ["red", nil, "red", "old"])
    }

    @Test func copiesTheResultWithoutReopeningVertices() {
        let input = Input()
        var output = IndexedPropertyMap<Int, String?>(count: 4, repeating: "old")
        var events: [Int] = []
        let strategy = Paint<Input>().observing { events.append($0) }
        let summary = strategy.coloring(in: input, storingIn: &output, observation: nil)
        #expect(input.listings == 1)
        #expect(events == [3])
        #expect(summary.isProper && summary.colorCount == 2)
        #expect((0 ..< 4).map { output[$0] } == ["red", "blue", "red", "old"])
    }

    @Test(arguments: [-1, 0, 1, 3])
    func cancellationStopsTheCopyAndInvalidatesTheSummary(stop: Int) async {
        await Task {
            let input = Input()
            var writes = 0
            var events = 0
            var output = IndexedPropertyMap<Int, String?>(count: 3, repeating: nil) { vertex in
                writes += 1
                if writes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
            let result = try? input.withTaskCancellation { graph in
                if stop == -1 { withUnsafeCurrentTask { $0?.cancel() } }
                let strategy = Paint<CancellableGraphView<Input>>()
                let summary = strategy.coloring(
                    in: graph,
                    storingIn: &output,
                    observation: .init { _ in
                        events += 1
                        if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                )
                #expect(!summary.isProper)
                return summary
            }
            #expect(result == nil)
            #expect(events == (stop < 0 ? 0 : 1))
            #expect(writes == max(stop, 0))
        }.value
    }
}
