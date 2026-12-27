#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ComplementCancellationTests {
        private final class Vertex: Hashable {
            var compare: (() -> Void)?
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool {
                lhs.compare?()
                return lhs === rhs
            }

            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private final class Input: VertexListGraph, EdgeLookupGraph {
            typealias VertexDescriptor = Vertex
            typealias EdgeDescriptor = Int
            let earlier = (0 ..< 32).map { _ in Vertex() }
            let prefix = Vertex()
            let source = Vertex()
            let destination = Vertex()
            var lookups = 0

            func vertices() -> [Vertex] { earlier + [prefix, source, destination] }
            func edge(from source: Vertex, to destination: Vertex) -> Int? {
                lookups += 1
                return nil
            }
        }

        @Test(arguments: [false, true])
        func interruptedMembershipStopsBeforeAnotherComparisonOrHash(row: Bool) async {
            await Task {
                let input = Input()
                var comparisons = 0
                var hashes = 0
                input.prefix.compare = {
                    comparisons += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                input.prefix.onHash = { if Task.isCancelled { hashes += 1 } }
                try? input.withTaskCancellation { graph in
                    let complement = graph.complement()
                    if row {
                        var iterator = complement.outgoingEdges(of: input.source).makeIterator()
                        #expect(iterator.next() == nil)
                    } else {
                        #expect(complement.edge(from: input.source, to: input.destination) == nil)
                    }
                }
                #expect(Task.isCancelled)
                #expect(comparisons == 1)
                #expect(hashes == 0)
                #expect(input.lookups == 0)
            }.value
        }
    }
#endif
