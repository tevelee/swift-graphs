import Graphs
import Testing

struct SearchRowInterruptionTests {
    private final class Vertex: Hashable {
        var lateHashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private enum Query: CaseIterable {
        case saved, sorted, filtered
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            case simple
        #endif
    }

    @Test(arguments: Query.allCases)
    private func interruptedProviderStopsBeforeCachingItsRow(_ query: Query) async {
        await Task {
            let start = Vertex()
            let end = Vertex()
            var requests = 0
            let input = LazyIncidenceGraph(neighbors: { (_: Vertex) in
                requests += 1
                withUnsafeCurrentTask { $0?.cancel() }
                return [end]
            }).withVertices([start, end])

            try? input.withTaskCancellation { graph in
                func save<G: IncidenceGraph & VertexListGraph>(_ source: G)
                where G.VertexDescriptor == Vertex, G.EdgeDescriptor == SimpleEdge<Vertex> {
                    let result = source.shortestPaths(from: start, using: .bfs().recordingAllPredecessors())
                    #expect(!result.isComplete)
                }
                switch query {
                    case .saved: save(graph)
                    case .sorted: save(graph.orderingOutgoingEdges { _, _ in false })
                    case .filtered: save(graph.orderingOutgoingEdges { _, _ in false }.filterEdges { _ in true })
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        case .simple:
                            var iterator = graph.allPaths(from: start, to: end).makeIterator()
                            #expect(iterator.next() == nil)
                    #endif
                }
            }

            #expect(Task.isCancelled && requests == 1)
            #expect(start.lateHashes == 0)
        }.value
    }
}
