import Graphs
import Testing

struct CancellableSequenceTests {
    private final class Input: BipartiteGraph, VertexListGraph, IncidenceGraph {
        let stop: Int?
        var trace: [String] = []

        init(stop: Int? = nil) { self.stop = stop }

        func read(_ operation: String) {
            trace.append(operation)
            if trace.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        private func listing(_ name: String, _ values: [Int]) -> AnySequence<Int> {
            read(name)
            return AnySequence {
                self.read("\(name).makeIterator")
                var iterator = values.makeIterator()
                return AnyIterator {
                    self.read("\(name).next")
                    return iterator.next()
                }
            }
        }

        var vertexCount: Int { 4 }
        func vertices() -> AnySequence<Int> { listing("vertices", [0, 1, 2, 3]) }
        func leftPartition() -> AnySequence<Int> { listing("left", [0, 1]) }
        func rightPartition() -> AnySequence<Int> { listing("right", [2, 3]) }
        func partition(of vertex: Int) -> BipartitePartition? { vertex < 2 ? .left : .right }

        // Two independent pairs with opposite edge orientations.
        func outgoingEdges(of vertex: Int) -> AnySequence<Int> { listing("row \(vertex)", outDegree(of: vertex) == 1 ? [vertex] : []) }
        func outDegree(of vertex: Int) -> Int { vertex == 0 || vertex == 3 ? 1 : 0 }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? {
            read("destination")
            return edge == 0 ? 2 : 1
        }
    }

    @Test(arguments: 1 ... 4)
    func interruptedListingYieldsNoElement(stop: Int) async {
        await Task {
            let input = Input(stop: stop)
            let result = try? input.withTaskCancellation { graph in
                input.read("before")
                let vertices = Array(graph.vertices())
                #expect(vertices.isEmpty)
                return vertices
            }
            #expect(result == nil)
            #expect(input.trace.count == stop)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        enum Method: CaseIterable, Sendable {
            case hopcroftKarp, hungarian, blossom
        }

        private static func match(_ method: Method, in graph: CancellableGraphView<Input>) -> Int {
            graph.base.read("before")
            switch method {
                case .hopcroftKarp:
                    return graph.maximumMatching(using: .hopcroftKarp().observing { _ in graph.base.read("event") }).matchingSize
                case .hungarian:
                    let cost = CostDefinition<CancellableGraphView<Input>, Int>.edge { _ in
                        graph.base.read("cost")
                        return 1
                    }
                    return graph.maximumMatching(using: .hungarian(minimizing: cost).observing { _ in graph.base.read("event") }).matchingSize
                case .blossom:
                    return graph.maximumMatching(using: .blossom().observing { _ in graph.base.read("event") }).matchingSize
            }
        }

        @Test(arguments: Method.allCases)
        func matchingStopsAtEachInputRead(_ method: Method) async throws {
            let input = Input()
            let size = try input.withTaskCancellation { Self.match(method, in: $0) }
            #expect(size == 2)
            let expected = input.trace
            for stop in 1 ... expected.count {
                await Task {
                    let interrupted = Input(stop: stop)
                    let result = try? interrupted.withTaskCancellation { graph in
                        let count = Self.match(method, in: graph)
                        #expect(count == 0)
                        return count
                    }
                    #expect(result == nil)
                    #expect(interrupted.trace == Array(expected.prefix(stop)))
                }.value
            }
        }
    #endif
}
