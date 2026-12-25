import Testing

@testable import Graphs

struct BoundedDFSWorkTests {
    @Test(arguments: [UInt(1), 2, 10])
    func shallowPassClassifiesEdgesWithoutRecordingReopeningDepths(limit: UInt) {
        var graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1)])
        if limit == 1 { _ = graph.addEdge(from: 2, to: 3) }
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        let strategy = DepthFirstSearch<Graph>().withinDepth(limit, revisiting: .whenShallower)
        var cross: [SimpleEdge<Int>] = []
        let search = strategy.search(
            from: 0,
            in: graph,
            observation: .init { event in
                if case .crossEdgeTraversed(let edge) = event { cross.append(edge) }
            }
        )
        var iterator = search.makeIterator()
        var finished: [Int] = []
        while let result = iterator.next() { finished.append(result.currentVertex) }
        #expect(finished == [1, 2, 0])
        #expect(cross == [SimpleEdge(source: 2, destination: 1)])
        #expect(iterator.forest.depthBound?.encounteredCutoff == (limit == 1))
        #expect(iterator.forest.depthBound?.depths.values.isEmpty == true)
    }

    @Test func reopeningAtDepthOnePreventsLaterLongerRoutes() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (0, 3), (0, 4), (4, 3)])
        let visits = graph.search(from: 0, using: .dfs().withinDepth(10, revisiting: .whenShallower))
        let depths = visits.filter { $0.currentVertex == 3 }.map { $0.depth() }
        #expect(depths == [3, 1])
    }
}
