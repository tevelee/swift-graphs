import Graphs
import Testing

struct PathStatusConstructionTests {
    private typealias Row = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>

    @Test(arguments: [ShortestPathStatus.complete, .incomplete, .negativeCycle])
    func statusControlsSavedAndBoundLookups(status: ShortestPathStatus) {
        let graph = InlineGraph(edges: [(0, 1)])
        let row = Row(source: 0, distances: [0: .finite(0), 1: .finite(1)], predecessors: [1: graph.edges()[0]], status: status)
        let bound = BoundPaths(graph: graph, paths: row)
        #expect(row.status == status)
        #expect(bound.status == status)
        #expect(row.isComplete == (status != .incomplete))
        #expect(bound.isComplete == row.isComplete)
        #expect(row.hasNegativeCycle == (status == .negativeCycle))
        #expect(row.distances[1] == .finite(1))
        #expect(row.distanceMap[1] == (status == .negativeCycle ? nil : .finite(1)))
        #expect(bound.path(to: 1)?.vertices == (status == .negativeCycle ? nil : [0, 1]))
        #expect((bound.tree() != nil) == (status == .complete))
    }

    @Test func aSourceIsOptionalAndExistingFlagsRemainIndependent() {
        let row = Row(distances: [1: .finite(2)], predecessors: [:], status: .incomplete)
        #expect(row.source == nil)
        #expect(row.distance(to: 1) == .finite(2))
        let earlier = Row(distances: row.distances, predecessors: [:], hasNegativeCycle: true, isComplete: false)
        #expect(earlier.status == .negativeCycle)
        #expect(!earlier.isComplete)
        #expect(earlier.distance(to: 1) == nil)
    }
}
