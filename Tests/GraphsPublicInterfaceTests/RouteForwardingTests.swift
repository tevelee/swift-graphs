import Graphs
import Testing

struct RouteForwardingTests {
    @Test func genericClientCanReturnBoundRouteQueries() {
        func queries<G: IncidenceGraph>(
            _ graph: G
        ) -> (
            distance: (Int, Int) -> Int?,
            path: (Int, Int) -> GraphPath<Int, G.EdgeDescriptor>?
        ) where G.VertexDescriptor == Int {
            (graph.unweightedDistance(from:to:), graph.shortestPath(from:to:))
        }

        let query = queries(InlineGraph(edges: [(0, 1), (1, 2)]))
        #expect(query.distance(0, 2) == 2)
        #expect(query.path(0, 2)?.vertices == [0, 1, 2])
        #expect(query.distance(2, 0) == nil)
        #expect(query.path(2, 0) == nil)
    }
}
