import Testing

@testable import Graphs

struct BoundedDFSWorkTests {
    @Test func shallowPassClassifiesEdgesWithoutRecordingReopeningDepths() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
        typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
        let strategy = DFSSearch<Graph>().withinDepth(1, revisiting: .whenShallower)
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
        #expect(iterator.forest.depthBound?.encounteredCutoff == true)
        #expect(iterator.forest.depthBound?.depths.values.isEmpty == true)
    }
}
