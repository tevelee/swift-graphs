import Graphs
import Testing

struct SavedRowSetupTests {
    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    enum Method: CaseIterable, Sendable {
        case bfs
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case dijkstra, uniformCost, dial, zeroOne
        #endif
    }

    @Test(arguments: Method.allCases, [1, 3])
    func cancellingBufferedDistancesStopsBeforeSearch(_ method: Method, stop: Int) async throws {
        try await Task {
            let vertices = [Vertex(), Vertex(), Vertex(), Vertex()]
            let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in [] }.withVertices(vertices)
            let view = try graph.withTaskCancellation { $0 }
            var laterKeys = 0
            var events = 0
            vertices[stop].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
            for vertex in vertices where vertex !== vertices[stop] {
                vertex.onHash = { if Task.isCancelled { laterKeys += 1 } }
            }

            func check<S: Sequence>(_ rows: S) {
                var iterator = rows.makeIterator()
                #expect(iterator.next() == nil)
                #expect(iterator.next() == nil)
            }
            switch method {
                case .bfs:
                    check(view.shortestPathRows(using: .bfs().observing { _ in events += 1 }))
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    case .dijkstra:
                        check(view.shortestPathRows(using: .dijkstra(weight: .unit).observing { _ in events += 1 }))
                    case .uniformCost:
                        check(view.shortestPathRows(using: .uniformCostSearch(weight: .unit).observing { _ in events += 1 }))
                    case .dial:
                        check(view.shortestPathRows(using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)).observing { _ in events += 1 }))
                    case .zeroOne:
                        check(view.shortestPathRows(using: .zeroOneBFS(weight: .uniform(1)).observing { _ in events += 1 }))
                #endif
            }
            #expect(Task.isCancelled)
            #expect(laterKeys == 0)
            #expect(events == 0)
            for vertex in vertices { vertex.onHash = nil }
            let row = graph.shortestPaths(from: vertices[0], using: .bfs())
            #expect(row.isComplete && row.distances.count == vertices.count)
        }.value
    }

    @Test func alreadyCancelledSearchDoesNotDiscoverItsRoot() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            let view = try graph.withTaskCancellation { $0 }
            var events = 0
            withUnsafeCurrentTask { $0?.cancel() }
            let row = view.shortestPaths(from: 0, using: .bfs().observing { _ in events += 1 })
            #expect(!row.isComplete && row.distances.isEmpty && row.predecessors.isEmpty)
            #expect(events == 0)
            #expect(graph.shortestPaths(from: 0, using: .bfs()).distance(to: 1) == .finite(1))
        }.value
    }
}
