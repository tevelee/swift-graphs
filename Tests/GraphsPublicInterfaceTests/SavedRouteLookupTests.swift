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
            let iterator = saved.unbound.paths(to: root, in: view).makeIterator()
            var reads = 0
            root.onRead = {
                reads += 1
                withUnsafeCurrentTask { $0?.cancel() }
            }
            #expect(iterator.next() == nil)
            #expect(Task.isCancelled && reads == 1)
            root.onRead = nil
            #expect(saved.paths(to: root).map(\.vertices) == [[root]])
        }.value
    }

    @MainActor
    @Test func cancellationDuringRootSelectionCannotPublishAView() async throws {
        let root = Vertex()
        let graph = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(root, root)])
        let saved = graph.shortestPaths(from: root, using: .bfs().recordingAllPredecessors())
        let view = try graph.withTaskCancellation { $0 }

        // Measure the actual key callbacks, including the final membership check.
        var reads = 0
        root.onRead = { reads += 1 }
        _ = try #require(saved.unbound.predecessorSubgraph(to: root, in: view))
        let total = reads
        try #require(total > 0)
        for limit in 1 ... total {
            await Task { @MainActor in
                var count = 0
                root.onRead = {
                    count += 1
                    if count == limit { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let selected = saved.unbound.predecessorSubgraph(to: root, in: view)
                root.onRead = nil
                #expect(Task.isCancelled)
                #expect(selected == nil, "Cancelled at key callback \(limit) of \(total)")
            }.value
        }
        let fresh = try #require(saved.unbound.predecessorSubgraph(to: root, in: view))
        #expect(Array(fresh.vertices()) == [root])
    }

    @Test func cancellationInAnEdgeHashSkipsTheParentLookup() async throws {
        struct Link: EdgeProtocol, Hashable {
            let source: Vertex
            let destination: Vertex
            let identity: Vertex

            func hash(into hasher: inout Hasher) { hasher.combine(identity) }
        }

        try await Task {
            let root = Vertex()
            let end = Vertex()
            let identity = Vertex()
            var graph = InlineGraph<Vertex, Link>()
            _ = graph.addEdge(Link(source: root, destination: end, identity: identity))
            let saved = graph.shortestPaths(from: root, using: .bfs().recordingAllPredecessors())
            let view = try graph.withTaskCancellation { $0 }
            var lateReads = 0
            identity.onRead = { withUnsafeCurrentTask { $0?.cancel() } }
            root.onRead = { if Task.isCancelled { lateReads += 1 } }
            let selected = saved.unbound.predecessorSubgraph(to: end, in: view)
            #expect(Task.isCancelled && selected == nil)
            #expect(lateReads == 0)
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
            let routes = saved.unbound.paths(to: end, in: view)
            var reads = 0
            root.onRead = { reads += 1 }
            end.onRead = { reads += 1 }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(single.unbound.path(to: end, in: view) == nil)
            #expect(saved.unbound.path(to: end, in: view) == nil)
            #expect(saved.unbound.predecessorSubgraph(to: end, in: view) == nil)
            #expect(saved.unbound.allPaths(to: end, in: view).isEmpty)
            #expect(saved.unbound.paths(to: end, in: view).makeIterator().next() == nil)
            #expect(routes.makeIterator().next() == nil)
            #expect(pairs.path(from: root, to: end, in: view) == nil)
            #expect(reads == 0)
            #expect(single.path(to: end)?.edges.count == 1)
            #expect(saved.allPaths(to: end).count == 1)
            #expect(pairs.path(from: root, to: end, in: graph)?.edges.count == 1)
        }.value
    }
}
