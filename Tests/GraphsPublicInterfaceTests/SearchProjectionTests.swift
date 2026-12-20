import Graphs
import Testing

struct SearchProjectionTests {
    private final class Vertex: Hashable {
        var lateHashes = 0

        var cancelOnMatch = false

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            guard lhs === rhs else { return false }
            if lhs.cancelOnMatch { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }
        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private final class Link: IncidenceGraph {
        typealias VertexDescriptor = Vertex
        typealias EdgeDescriptor = Int
        let start = Vertex()
        let end = Vertex()
        var reads: [String] = []
        var limit = 0

        func outgoingEdges(of vertex: Vertex) -> [Int] { vertex === start ? [0] : [] }
        func source(of edge: Int) -> Vertex? {
            record("source")
            return start
        }
        func destination(of edge: Int) -> Vertex? {
            record("destination")
            return end
        }
        private func record(_ read: String) {
            reads.append(read)
            if reads.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }

    enum Projection: CaseIterable {
        case forest
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case weightedTree, weightedForest
        #endif
    }

    @Test(arguments: Projection.allCases, 2 ... 4)
    func interruptedParentReadsStopBeforeIndexing(_ projection: Projection, limit: Int) async throws {
        try await Task {
            let input = Link()
            input.limit = limit
            let graph = try input.withTaskCancellation { $0 }
            let count: Int?
            switch projection {
                case .forest:
                    count = graph.searchForest(fromAnyOf: [input.start], using: .bfs())?.vertexCount
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    case .weightedTree:
                        count = graph.searchTree(from: input.start, using: .dijkstra(weight: .uniform(UInt(1))))?.vertexCount
                    case .weightedForest:
                        count = graph.searchForest(fromAnyOf: [input.start], using: .dijkstra(weight: .uniform(UInt(1))))?.vertexCount
                #endif
            }
            // The search discovers the endpoint. The projection then validates the incoming edge.
            #expect(input.reads == Array(["destination", "destination", "source"].prefix(limit)))
            #expect(count == (limit > 3 ? 2 : nil))
            #expect(input.start.lateHashes == 0)
            #expect(input.end.lateHashes == 0)
        }.value
    }

    @Test func interruptedChildLookupDoesNotIndexTheChild() async throws {
        try await Task {
            let input = Link()
            let graph = try input.withTaskCancellation { $0 }
            let tree = graph.searchTree(
                from: input.start,
                using: .bfs().observing { event in
                    // After the leaf finishes, the tree builder looks up the root's children.
                    if case .vertexFinished(let vertex) = event, vertex === input.end { input.start.cancelOnMatch = true }
                }
            )
            #expect(Task.isCancelled)
            #expect(tree == nil)
            #expect(input.end.lateHashes == 0)
        }.value
    }

    @Test(arguments: [false, true])
    func reopenedTreeStopsAfterReadingTheParent(cancel: Bool) async throws {
        try await Task {
            let input = Link()
            input.limit = cancel ? 2 : 0
            let graph = try input.withTaskCancellation { $0 }
            let tree = graph.searchTree(from: input.start, using: .dfs().withinDepth(2, revisiting: .whenShallower))
            #expect(input.reads == ["destination", "source"])
            #expect(tree?.vertexCount == (cancel ? nil : 2))
            #expect(input.start.lateHashes == 0)
            #expect(input.end.lateHashes == 0)
        }.value
    }
}
