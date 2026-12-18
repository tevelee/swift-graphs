import Graphs
import Testing

struct VisitProjectionTests {
    final class Chain: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var sources: [Int] = []
        var stop: Int?

        var shortcut = false
        func outgoingEdges(of vertex: Int) -> [Int] {
            if shortcut && vertex == 0 { return [1, 4] }
            return vertex < 3 ? [vertex + 1] : []
        }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
        func source(of edge: Int) -> Int? {
            sources.append(edge)
            if edge == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 4 ? 0 : edge - 1
        }
        func destination(of edge: Int) -> Int? { edge == 4 ? 3 : edge }
    }

    enum Projection: CaseIterable {
        case vertices, edges, arrivals

        func read(_ visit: some SearchTreeVisit<Int, Int>, in graph: some IncidenceGraph<Int, Int>) -> [Int] {
            switch self {
                case .vertices: visit.vertices(in: graph)
                case .edges: visit.edges(in: graph)
                case .arrivals: visit.path(in: graph).map(\.vertex)
            }
        }
    }

    @Test(arguments: Projection.allCases, [0, 3, 1])
    func cancellingAParentLookupDiscardsTheWholeProjection(projection: Projection, stop: Int) async throws {
        try await Task {
            let input = Chain()
            let visit = try #require(input.search(from: 0, using: .bfs()).first { $0.currentVertex == 3 })
            input.sources = []
            input.stop = stop
            let completed = try? input.withTaskCancellation { graph in
                if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                #expect(projection.read(visit, in: graph).isEmpty)
                #expect(visit.vertices(to: 3, in: graph).isEmpty)
                #expect(visit.edges(to: 3, in: graph).isEmpty)
                #expect(visit.path(to: 3, in: graph).isEmpty)
                return true
            }
            #expect(completed == nil)
            #expect(input.sources == (stop == 0 ? [] : Array((stop ... 3).reversed())))
            #expect(projection.read(visit, in: input) == (projection == .vertices ? [0, 1, 2, 3] : [1, 2, 3]))
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func cancellingTheSpurWalkStopsAtTheFirstParent() async {
            await Task {
                let input = Chain()
                input.shortcut = true
                let completed = try? input.withTaskCancellation { graph in
                    var alternative = false
                    let cost = CostDefinition<CancellableGraphView<Chain>, UInt> { edge, _ in
                        if alternative && edge == 3 {
                            input.sources = []
                            input.stop = 3
                        }
                        return 1
                    }
                    let paths = graph.allPaths(from: 0, to: 3, using: .yen(weight: cost))
                        .observing { if case .candidateAdded = $0 { Issue.record("Interrupted spur announced as a candidate") } }
                    let iterator = paths.makeIterator()
                    #expect(iterator.next()?.edges == [4])
                    alternative = true
                    #expect(iterator.next() == nil)
                    #expect(input.sources == [3])
                    return true
                }
                #expect(completed == nil)
            }.value
        }
    #endif
}
