import Graphs
import Testing

struct PropertyFilterTests {
    private final class Input: PropertyGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = String

        var reads = 0
        var checks = 0
        var cancelOnRead = false

        func vertices() -> [Int] { [0, 1, 2] }
        func edges() -> [String] { ["a", "b", "c"] }

        private func read() {
            reads += 1
            if cancelOnRead && reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
        }

        subscript(vertex: Int) -> VertexPropertyValues {
            read()
            return .init()
        }

        subscript(edge: String) -> EdgePropertyValues {
            read()
            return .init()
        }

        func accept() -> Bool {
            checks += 1
            if !cancelOnRead && checks == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }
    }

    @Test(arguments: [false, true], [false, true])
    func interruptedMatchesStayOutOfTheSequence(vertices: Bool, cancelOnRead: Bool) async {
        await Task {
            let input = Input()
            input.cancelOnRead = cancelOnRead
            let completed: Bool? = try? input.withTaskCancellation { graph in
                let stops = graph.vertices { _ in input.accept() }
                let links = graph.edges { _ in input.accept() }
                #expect(input.reads == 0 && input.checks == 0)
                if vertices {
                    #expect(Array(stops) == [0])
                } else {
                    #expect(Array(links) == ["a"])
                }
                return true
            }
            #expect(completed == nil)
            #expect(input.reads == 2)
            #expect(input.checks == (cancelOnRead ? 1 : 2))
            #expect(Array(input.vertices { _ in true }) == [0, 1, 2])
            #expect(Array(input.edges { _ in true }) == ["a", "b", "c"])
        }.value
    }
}
