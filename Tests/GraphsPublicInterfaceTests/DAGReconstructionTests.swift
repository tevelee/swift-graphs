import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    struct DAGReconstructionTests {
        @Test func inconsistentOrderCannotLoopWhileFollowingPredecessors() {
            let order = TopologicalSortResult(sortedVertices: [0, 1])
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 2)
                (1, 0, 3)
            }
            #expect(order.longestPath(in: graph, weight: .value) == nil)
        }

        @Test func invalidOrderCannotPublishAPartialCriticalPath() {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (1, 2, 1)])
            for vertices in [[0], [1, 0, 2], [0, 1, 2, 2], [0, 1, 2, 3], [0, 1, 1]] {
                let order = TopologicalSortResult(sortedVertices: vertices)
                #expect(order.longestPath(in: graph, weight: .value) == nil)
            }
        }

        @Test func criticalPathMustAccountForDisconnectedComponents() {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (2, 3, 7)])
            let partial = TopologicalSortResult(sortedVertices: [0, 1])
            #expect(partial.longestPath(in: graph, weight: .value) == nil)
            let complete = TopologicalSortResult(sortedVertices: [2, 0, 1, 3])
            #expect(complete.longestPath(in: graph, weight: .value)?.vertices == [2, 3])

            let cyclic = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (2, 2, 0)])
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2])
            #expect(order.longestPath(in: cyclic, weight: .value) == nil)
        }

        @Test func reconstructionCanUseEverySavedPredecessor() {
            let vertices = Array(0 ... 256)
            let graph = WeightedGraph<Int, Int> {
                for vertex in vertices.dropFirst() { (vertex - 1, vertex, 1) }
            }
            let order = TopologicalSortResult(sortedVertices: vertices)
            let path = order.longestPath(in: graph, weight: .value)
            #expect(path?.vertices == vertices)
            #expect(path?.edges.count == vertices.count - 1)
        }

        private final class Vertex: Hashable {
            var hashes = 0
            var stop: Int?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(ObjectIdentifier(self))
            }
        }

        enum Query: CaseIterable, Sendable {
            case shortest, longest, anywhere, saved
        }

        @Test(arguments: Query.allCases)
        func interruptedPredecessorRead(query: Query) async throws {
            func run(stop: Int?) throws -> (hashes: Int, cancelled: Bool, length: Int?) {
                let start = Vertex()
                let end = Vertex()
                let base = WeightedGraph<Vertex, Int> { (start, end, 1) }
                let graph = try base.withTaskCancellation { $0 }
                let order = TopologicalSortResult(sortedVertices: [start, end])
                // Count only the reads after the final weight. Graph construction
                // and route discovery can use different dictionary layouts.
                func cost() -> Int {
                    start.hashes = 0
                    start.stop = stop
                    return 1
                }
                let length: Int?
                switch query {
                    case .shortest:
                        length = graph.shortestPath(from: start, to: end, using: .dag(weight: .init { _, _ in cost() }))?.edges.count
                    case .longest:
                        length = graph.longestPath(from: start, to: end, weight: .init { _, _ in cost() })?.edges.count
                    case .anywhere:
                        length = graph.longestPath(weight: .init { _, _ in cost() })?.edges.count
                    case .saved:
                        length = order.longestPath(in: graph, weight: .init { _, _ in cost() })?.edges.count
                }
                return (start.hashes, Task.isCancelled, length)
            }
            let control = try run(stop: nil)
            try #require(control.length == 1)
            let result = try await Task { try run(stop: control.hashes) }.value
            #expect(result.cancelled)
            #expect(result.length == nil)
        }
    }
#endif
