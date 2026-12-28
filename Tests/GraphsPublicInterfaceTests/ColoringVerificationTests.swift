import Graphs
import Testing

struct ColoringVerificationTests {
    @Test func aChangedGraphCanInvalidateOrRestoreAnAssignment() throws {
        let path = InlineGraph(edges: [(0, 1), (2, 1)])
        let triangle = InlineGraph(edges: [(0, 1), (2, 1), (2, 0)])
        for reported in [false, true] {
            let saved = GraphColoring(vertexColors: [0: "am", 1: "pm", 2: "am"], isProper: reported)
            try saved.verify(in: path)
            #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: triangle) }
            #expect(saved.isProper == reported)
        }
    }

    @Test func everyListedVertexNeedsExactlyOneAssignment() throws {
        let graph = InlineGraph(vertices: [0, 1, 2], edges: [(0, 1)])
        let colors: [Int: Int?] = [0: nil, 1: 1, 2: 2]
        let saved = GraphColoring(vertexColors: colors, isProper: true)
        try saved.verify(in: graph)
        let loop = InlineGraph(vertices: [0, 1, 2], edges: [(0, 0)])
        #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: loop) }
        for order in [[0, 1], [0, 1, 1], [0, 1, 3], [0, 1, 2, 3]] {
            let invalid = GraphColoring(vertexColors: colors, vertices: order, isProper: true)
            #expect(throws: VerificationError.invalidPartition) { try invalid.verify(in: graph) }
        }
        let missing = GraphColoring(vertexColors: [0: 0, 1: 1], isProper: true)
        #expect(throws: VerificationError.invalidPartition) { try missing.verify(in: graph) }
        let extra = GraphColoring(vertexColors: [0: 0, 1: 1, 2: 2, 3: 3], isProper: true)
        #expect(throws: VerificationError.invalidPartition) { try extra.verify(in: graph) }
    }

    @Test func eachRowIsOpenedOnceEvenWithRepeatedVertices() throws {
        final class Input: IncidenceGraph, VertexListGraph {
            let listing = AnyIterator([0, 1, 0, 2, 1].makeIterator())
            var opened: [Int] = []
            func vertices() -> AnyIterator<Int> { listing }
            var vertexCount: Int { 3 }
            func outgoingEdges(of vertex: Int) -> [Int] {
                opened.append(vertex)
                return vertex == 2 ? [] : [vertex, vertex]
            }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge + 1 }
        }

        let graph = Input()
        let saved = GraphColoring(vertexColors: [0: 0, 1: 1, 2: 0], isProper: false)
        try saved.verify(in: graph.filterVertices { _ in true })
        #expect(graph.opened == [0, 1, 2])
    }

    @Test func cancellationDuringColorComparisonTakesPrecedence() async throws {
        final class Color: Hashable {
            var interrupt = false

            static func == (lhs: Color, rhs: Color) -> Bool {
                if lhs.interrupt || rhs.interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs === rhs
            }

            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        try await Task {
            let color = Color()
            let graph = InlineGraph(edges: [(0, 1)])
            let saved = GraphColoring(vertexColors: [0: color, 1: color], isProper: true)
            let checked = try graph.withTaskCancellation { $0 }
            color.interrupt = true
            #expect(throws: CancellationError.self) { try saved.verify(in: checked) }
            #expect(Task.isCancelled)
            #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: graph) }
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func builtinColoringsCanBeCheckedAgainstTheSameConflicts() throws {
            let graph = InlineGraph(vertices: 0 ... 4, edges: [(0, 1), (2, 1), (2, 0), (3, 0)])
            try graph.coloring().verify(in: graph)
            try graph.coloring(using: .dsatur()).verify(in: graph)
            try graph.coloring(using: .welshPowell()).verify(in: graph)
        }
    #endif
}
