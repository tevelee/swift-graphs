import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    struct DAGDistanceCancellationTests {
        private final class Vertex: Hashable {
            var hashes = 0
            var stop: Int?
            var hashesAfterCancellation = 0

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                if Task.isCancelled { hashesAfterCancellation += 1 }
                hashes += 1
                if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct Ordered: TopologicallyOrderedGraph {
            typealias VertexDescriptor = Vertex
            typealias EdgeDescriptor = Int
            let start = Vertex()
            let end = Vertex()
            var topologicalOrder: [Vertex] { [start, end] }
            func vertices() -> [Vertex] { topologicalOrder }
            func source(of edge: Int) -> Vertex? { start }
            func destination(of edge: Int) -> Vertex? { end }
            func outgoingEdges(of vertex: Vertex) -> [Int] { vertex === start ? [0] : [] }
        }

        enum Query: CaseIterable, Sendable {
            case counts, critical
        }

        @Test(arguments: Query.allCases)
        func interruptedVertexLookupCannotPublishAResult(query: Query) async throws {
            // Derive the number of lookups from a complete run. The dictionary
            // implementation is free to change how often it hashes a vertex.
            func run(stop: Int?) throws -> (hashes: Int, cancelled: Bool, published: Bool) {
                let input = Ordered()
                let graph = try input.withTaskCancellation { $0 }
                input.start.stop = stop
                let published: Bool
                switch query {
                    case .counts:
                        published = graph.pathCounts(from: input.start) != nil
                    case .critical:
                        published = graph.longestPathSubgraph(from: input.start, to: input.end, weight: .init { _, _ in 1 }) != nil
                }
                return (input.start.hashes, Task.isCancelled, published)
            }
            let control = try run(stop: nil)
            #expect(control.published)
            try #require(control.hashes > 0)
            for stop in 1 ... control.hashes {
                let result = try await Task { try run(stop: stop) }.value
                if stop == 1 { #expect(result.cancelled) }
                #expect(!result.cancelled || !result.published, "hash \(stop)")
            }
        }

        @Test func cancelledWeightDoesNotTouchTheDestinationLabel() async throws {
            try await Task {
                let input = Ordered()
                let graph = try input.withTaskCancellation { $0 }
                let row = graph.checkedLongestDistances(
                    from: input.start,
                    weight: .init { _, _ in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return 1
                    }
                )
                #expect(row == nil)
                #expect(input.end.hashesAfterCancellation == 0)
            }.value
        }
    }
#endif
