#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct PartnerCopyTests {
        private final class Vertex: Hashable {
            let slot: Int
            var hashes = 0

            init(_ slot: Int) { self.slot = slot }
            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(slot)
            }
        }

        private struct Saved: GeneralMatchingAlgorithm {
            typealias Graph = InlineGraph<Vertex, SimpleEdge<Vertex>>
            typealias Event = Never
            let result: GeneralMatchingResult<Vertex, SimpleEdge<Vertex>>

            func maximumMatching(in graph: Graph, observation: AlgorithmObservation<Never>?) -> GeneralMatchingResult<Vertex, SimpleEdge<Vertex>> {
                result
            }
        }

        @Test func copyingSavedPairsToAnIndexedMapNeedsNoVertexHashes() {
            let vertices = (0 ..< 3).map(Vertex.init)
            let edge = SimpleEdge(source: vertices[0], destination: vertices[1])
            let graph = Saved.Graph(vertices: vertices, edges: [edge])
            let saved = Saved(result: GeneralMatchingResult(vertices: vertices, pairs: [(vertices[0], vertices[1], edge)]))
            var partners = IndexedPropertyMap<Vertex, Vertex?>(count: 3, repeating: vertices[0], index: \.slot)
            for vertex in vertices { vertex.hashes = 0 }
            let count = graph.maximumMatching(storingPartnersIn: &partners, using: saved)
            #expect(count == 1)
            #expect(vertices.map(\.hashes) == [0, 0, 0])
            #expect(partners[vertices[0]] === vertices[1])
            #expect(partners[vertices[1]] === vertices[0])
            #expect(partners[vertices[2]] == nil)
        }

        @Test func anOptionalPartnerIsDistinctFromAnUnmatchedVertex() {
            let graph = InlineGraph<Int?, SimpleEdge<Int?>>(vertices: [nil, 1, 2], edges: [(nil, 1)])
            var partners = IndexedPropertyMap<Int?, Int??>(count: 3, repeating: .some(2)) { $0 ?? 0 }
            let count = graph.maximumMatching(storingPartnersIn: &partners, using: .blossom())
            #expect(count == 1)
            #expect(partners[nil] == .some(1))
            #expect(partners[1] == .some(nil))
            #expect(partners[2] == .none)
        }

        @Test func cancellationBetweenWritesSkipsTheReverseAssignment() async throws {
            try await Task {
                let graph = InlineGraph(edges: [(0, 1)])
                let view = try graph.withTaskCancellation { $0 }
                var writes = 0
                var partners = IndexedPropertyMap<Int, Int?>(count: 2, repeating: nil) { vertex in
                    writes += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                    return vertex
                }
                let count = view.maximumMatching(storingPartnersIn: &partners, using: .blossom())
                #expect(count == 0)
                #expect(writes == 1)
            }.value
        }
    }
#endif
