import Graphs
import Testing

struct SavedRouteLookupTests {
    private final class Vertex: Hashable {
        var onRead: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            lhs.onRead?()
            return lhs === rhs
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onRead?()
        }
    }

    @Test func cancellingTheLastSourceComparisonCannotYieldARoute() async throws {
        try await Task {
            let root = Vertex()
            let graph = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(root, root)])
            let saved = graph.shortestPaths(from: root, using: .bfs().recordingAllPredecessors())
            let view = try graph.withTaskCancellation { $0 }
            let iterator = saved.paths(to: root, in: view).makeIterator()
            var reads = 0
            root.onRead = {
                reads += 1
                withUnsafeCurrentTask { $0?.cancel() }
            }
            #expect(iterator.next() == nil)
            #expect(Task.isCancelled && reads == 1)
            root.onRead = nil
            #expect(saved.paths(to: root, in: graph).map(\.vertices) == [[root]])
        }.value
    }

    @Test func cancelledQueriesSkipSavedKeys() async throws {
        try await Task {
            let root = Vertex()
            let end = Vertex()
            let graph = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(root, end)])
            let single = graph.shortestPaths(from: root, using: .bfs())
            let saved = graph.shortestPaths(from: root, using: .bfs().recordingAllPredecessors())
            let pairs = graph.shortestPathsForAllPairs(using: .bfs().allPairs())
            let view = try graph.withTaskCancellation { $0 }
            let routes = saved.paths(to: end, in: view)
            var reads = 0
            root.onRead = { reads += 1 }
            end.onRead = { reads += 1 }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(single.path(to: end, in: view) == nil)
            #expect(saved.path(to: end, in: view) == nil)
            #expect(saved.allPaths(to: end, in: view).isEmpty)
            #expect(saved.paths(to: end, in: view).makeIterator().next() == nil)
            #expect(routes.makeIterator().next() == nil)
            #expect(pairs.path(from: root, to: end, in: view) == nil)
            #expect(reads == 0)
            #expect(single.path(to: end, in: graph)?.edges.count == 1)
            #expect(saved.allPaths(to: end, in: graph).count == 1)
            #expect(pairs.path(from: root, to: end, in: graph)?.edges.count == 1)
        }.value
    }
}
