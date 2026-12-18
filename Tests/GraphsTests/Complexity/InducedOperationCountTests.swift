import Graphs
import Testing

struct InducedOperationCountTests {
    @Test func nestedSelectionsResolveEachEndpointOnlyOnce() {
        let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 2), (1, 1), (3, 0)])
        let first = graph.induced(by: [0, 1, 2])
        let second = first.induced(by: [0, 1, 3])
        let view = second.induced(by: [1, 0, 2]).induced(by: 0 ..< 4)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(view.vertices() == [0, 1])
        #expect(view.destination(of: 0) == 1)
        #expect(graph.sources == [0])
        #expect(graph.destinations == [0])
        #expect(view.source(of: 1) == nil)
        #expect(view.destination(of: 3) == nil)
        #expect(view.source(of: 2) == 1)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(Array(view.edges()) == [0, 2])
    }
}

extension InducedOperationCountTests {
    @Test func mixedSelectionsResolveEachEndpointOnlyOnce() {
        let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 1), (2, 0), (1, 3)])
        let inner = graph.induced(by: [0, 1, 2]).filterEdges { $0 != 1 }
        let outer = inner.reversed().induced(by: [0, 1]).memoized().filterVertices { _ in true }
        let view = outer.induced(by: [0, 1, 2])
        #expect(view.destination(of: 0) == 0)
        #expect(graph.sources == [0])
        #expect(graph.destinations == [0])
        #expect(view.source(of: 0) == 1)
        #expect(view.source(of: 1) == nil)
        #expect(view.destination(of: 2) == nil)
        #expect(view.source(of: 3) == nil)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(Array(view.outgoingEdges(of: 1)) == [0])
    }

    @Test func chainedFiltersReuseThePreviousSelection() {
        let graph = CountedGraph(vertices: 3, arcs: [(0, 1), (0, 1), (1, 2)])
        var checked: [Int] = []
        let first = graph.induced(by: [0, 1, 2]).filterEdges { $0 != 1 }
        let second = first.filtered(includeVertex: { $0 != 2 }, includeEdge: { _ in true })
        let view = second.filterEdges {
            checked.append($0)
            return true
        }.filterVertices { _ in true }
        #expect(view.destination(of: 0) == 1)
        #expect(graph.sources == [0])
        #expect(graph.destinations == [0])
        #expect(view.source(of: 1) == nil)
        #expect(view.destination(of: 2) == nil)
        #expect(checked == [0])
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
    }

    private enum Toll: EdgeProperty { static let defaultValue = 0 }

    @Test func undirectedSelectionsKeepOrientationWithoutReadingProperties() {
        let graph = CountedGraph(vertices: 2, arcs: [(0, 1), (0, 1)])
        var reads = 0
        let priced = graph.retainingEdges([0]).withEdgeProperty(for: Toll.self) { _, _ in
            reads += 1
            return 2
        }
        let view = priced.undirected().filterVertices { _ in true }.induced(by: [0, 1])
        #expect(view.source(of: .init(base: 0, flipped: true)) == 1)
        #expect(graph.sources == [0])
        #expect(graph.destinations == [0])
        #expect(view.source(of: .init(base: 0, flipped: false)) == 0)
        #expect(view.destination(of: .init(base: 1, flipped: true)) == nil)
        #expect(reads == 0)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
    }
}
