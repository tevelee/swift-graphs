import Graphs
import Testing

struct RouteCountTests {
    @Test(arguments: [127, 128, 255, 256])
    func parallelEdgesFitExactlyOrReportOverflow(_ copies: Int) {
        let graph = LazyIncidenceGraph { (v: Int) in
            v == 0 ? Array(repeating: 1, count: copies) : []
        }
        #expect(graph.shortestPathCount(from: 0, to: 1, as: Int8.self) == Int8(exactly: copies))
        #expect(graph.shortestPathCount(from: 0, to: 1, as: UInt8.self) == UInt8(exactly: copies))
        #expect(graph.shortestPathCount(from: 0, to: 1, as: Double.self) == Double(copies))
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(graph.pathCount(from: 0, to: 1, as: Int8.self) == Int8(exactly: copies))
            #expect(graph.pathCount(from: 0, to: 1, as: UInt8.self) == UInt8(exactly: copies))
            #expect(graph.pathCount(from: 0, to: 1, as: Double.self) == Double(copies))
        #endif
    }

    @Test func overflowFollowsOnlyEdgesThatContributeToTheGoal() {
        // The positive branch doubles at every step. The negative branch has
        // one route, and both reach the same goal after nine steps.
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            if v == 0 { return [1, 1, -1] }
            if abs(v) == 8 { return [9] }
            if v == 9 { return [] }
            return v > 0 ? [v + 1, v + 1] : [v - 1]
        }
        #expect(graph.shortestPathCount(from: 0, to: -8, as: UInt8.self) == 1)
        #expect(graph.shortestPathCount(from: 0, to: 10, as: UInt8.self) == 0)
        #expect(graph.shortestPathCount(from: 0, to: 9, as: UInt8.self) == nil)
        #expect(graph.shortestPathCount(from: 0, to: 9) == 257)
        #expect(graph.shortestPathCount(from: 0, to: 9, as: UInt8.self, using: .bfs().excluding([8])) == 1)
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(graph.pathCount(from: 0, to: 9, as: UInt8.self) == nil)
            #expect(graph.pathCount(from: 0, to: 9) == 257)
        #endif
    }

    @Test func theDefaultCountCanOverflowWithoutEnumeratingRoutes() {
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            v < Int.bitWidth ? [v + 1, v + 1] : []
        }
        #expect(graph.shortestPathCount(from: 0, to: Int.bitWidth - 1) == nil)
        #expect(graph.shortestPathCount(from: 0, to: Int.bitWidth - 1, as: UInt.self) == UInt(1) << (Int.bitWidth - 1))
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(graph.pathCount(from: 0, to: Int.bitWidth - 1) == nil)
            #expect(graph.pathCount(from: 0, to: Int.bitWidth, as: UInt.self) == nil)
        #endif
    }
}
