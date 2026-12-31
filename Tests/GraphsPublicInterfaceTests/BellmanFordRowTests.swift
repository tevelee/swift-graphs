#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BellmanFordRowTests {
        // Both routes cost two. Vertex order reaches 3 through 1 first.
        private class Roads: IncidenceGraph, VertexListGraph, EdgeValuedGraph {
            let links = [(0, 1, 3), (0, 2, 1), (1, 3, -1), (2, 3, 1)]
            var opened: [Int] = []
            var reads: [Int] = []
            var cancelAt: Int?
            func vertices() -> [Int] { [0, 1, 2, 3, 1] }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { opened.append(vertex) }
                if cancelAt == vertex { withUnsafeCurrentTask { $0?.cancel() } }
                return opened.contains(vertex) ? [] : links.indices.filter { links[$0].0 == vertex }
            }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
            subscript(edge: Int) -> Int {
                reads.append(edge)
                return links[edge].2
            }
        }

        private final class Listed: Roads, EdgeListGraph {
            func edges() -> [Int] { [1, 3, 0, 2] }
        }

        @Test func rowsShareTopologyAndReadCostsPerSource() {
            let roads = Roads()
            let rows = Array(roads.lazy.shortestPathsForAllPairs(repeating: .bellmanFord()))
            #expect(rows.map(\.source) == roads.vertices())
            #expect(rows.map { $0.distance(to: 3) } == [.finite(2), .finite(-1), .finite(1), .finite(0), .finite(-1)])
            #expect(roads.opened == [0, 1, 2, 3])
            #expect(roads.reads == roads.vertices().flatMap { _ in [0, 1, 2, 3] })
        }

        @Test func directedListingStillDecidesTiesAndEventOrder() {
            func route<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G, order: [Int]) -> [Int]?
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int, G.Payload == Int {
                var visited: [Int] = []
                let path = graph.shortestPath(from: 0, to: 3, using: .bellmanFord().observing(.edgeExamined) { visited.append($0) })
                #expect(Array(visited.prefix(order.count)) == order)
                return path?.edges
            }

            #expect(route(Roads(), order: [0, 1, 2, 3]) == [0, 2])
            let listed = Listed()
            #expect(route(listed, order: listed.edges()) == [1, 3])
            #expect(listed.opened.isEmpty)
        }

        @Test func cancellingWhenOpeningARowStopsBeforeTheNextOne() async {
            await Task {
                let roads = Roads()
                roads.cancelAt = 1
                _ = try? roads.withTaskCancellation { graph in
                    let paths = graph.shortestPaths(from: 0, using: .bellmanFord())
                    #expect(!paths.isComplete)
                }
                #expect(Task.isCancelled)
                #expect(roads.opened == [0, 1])
                #expect(roads.reads.isEmpty)
            }.value
        }
    }
#endif
