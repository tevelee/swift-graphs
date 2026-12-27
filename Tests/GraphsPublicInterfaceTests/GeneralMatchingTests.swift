#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct GeneralMatchingTests {
        @Test func contractsAnOddCycleAndKeepsOriginalEdges() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 1), (3, 1), (4, 4)])
            var sizes: [Int] = []
            var blossoms = 0
            typealias Cases = EdmondsBlossom<InlineGraph<Int, SimpleEdge<Int>>>.EventCases
            let result = graph.maximumMatching(
                using: .blossom()
                    .observing(Cases.matchingAugmented) { sizes.append($0) }
                    .observing(Cases.blossomContracted) { _ in blossoms += 1 }
            )
            #expect(blossoms > 0)
            #expect(sizes == [1, 2])
            #expect(result.matchingSize == 2)
            #expect(result.treeCount == 3)
            #expect(result.edges().map(\.base) == result.matchingEdges)
            #expect(result.edge(from: 1, to: 3)?.base == SimpleEdge(source: 3, destination: 1))
            #expect(result.forest()?.trees.map(\.vertexCount).sorted() == [1, 2, 2])
            #expect(result.unmatchedVertices == [4])
            #expect(result.matchedVertices == [0, 1, 2, 3])
            #expect(result.partner(of: 3) == 1)
            #expect(result.partner(of: 1) == 3)
            #expect(result.partner(of: 4) == nil)
            #expect(Set(result.matchingEdges) == [SimpleEdge(source: 2, destination: 0), SimpleEdge(source: 3, destination: 1)])
            var map = IndexedPropertyMap(count: 5, repeating: Int?.some(99))
            let size = graph.maximumMatching(storingPartnersIn: &map, using: .blossom())
            #expect(size == 2)
            #expect(graph.vertices().allSatisfy { map[$0] == result.partner(of: $0) })
        }

        @Test func everySearchStartsFromACleanTree() {
            // Contract cycles inside cycles, then repeat the same component next to it.
            let component = [
                (0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3), (5, 6), (6, 7), (7, 8), (8, 6), (1, 8), (9, 4), (9, 10), (11, 9),
            ]
            let size = 12
            let copies = 4
            var traces = Array(repeating: [String](), count: copies)
            var pairs = 0
            var copy = 0
            let graph = InlineGraph(
                vertices: Array(0 ..< size * copies),
                edges: (0 ..< copies).flatMap { copy in component.map { ($0.0 + copy * size, $0.1 + copy * size) } }
            )
            let result = graph.maximumMatching(
                using: .blossom().observing { event in
                    switch event {
                        case .vertexExamined(let vertex):
                            copy = vertex / size
                            traces[copy].append("examined \(vertex % size)")
                        case .blossomContracted(let base): traces[copy].append("contracted to \(base % size)")
                        case .matchingAugmented(let count):
                            traces[copy].append("augmented")
                            pairs = count
                        @unknown default: break
                    }
                }
            )
            #expect(traces[0].contains { $0.hasPrefix("contracted") })
            #expect(traces.allSatisfy { $0 == traces[0] })
            #expect(result.matchingSize == pairs)
            #expect(pairs == 5 * copies)
        }

        @Test func defaultPartnerMapUsesTheSameStrategyAsTheResult() throws {
            // The two strategies can choose different maximum matchings on these edges.
            let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: [3, 0, 1, 2, 4, 5], edges: [(0, 3), (0, 4), (1, 3), (2, 4)])
            let view = try #require(graph.bipartiteView(partition: { $0 < 3 ? .left : .right }))

            func general<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                var partners = IndexedPropertyMap(count: 7, repeating: Int?.some(99))
                let count = graph.maximumMatching(storingPartnersIn: &partners)
                let expected = graph.maximumMatching(using: .blossom())
                #expect(count == expected.matchingSize)
                #expect((0 ... 5).allSatisfy { partners[$0] == expected.partner(of: $0) })
                #expect(partners[6] == 99)
            }

            func bipartite<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                var partners = IndexedPropertyMap(count: 7, repeating: Int?.some(99))
                let count = graph.maximumMatching(storingPartnersIn: &partners)
                let expected = graph.maximumMatching(using: .hopcroftKarp())
                #expect(count == expected.matchingSize)
                #expect((0 ... 5).allSatisfy { partners[$0] == expected.partner(of: $0) })
                #expect(partners[6] == 99)
            }

            general(graph)
            general(view)
            bipartite(view)
        }

        @Test func preservesBipartiteDispatch() throws {
            let graph = InlineGraph(edges: [(1, 0), (2, 1), (3, 2)])
            let pairs = try #require(graph.bipartiteView())
            let original = pairs.maximumMatching()
            #expect(original.matchedLeftVertices.count == 2)
            #expect(original.treeCount == 2)
            #expect(original.edges().allSatisfy { original.partner(of: $0.source) == $0.destination })
            #expect(pairs.maximumMatching(using: .blossom()).matchingSize == original.matchingSize)
            let direct = EdmondsBlossom<InlineGraph<Int, SimpleEdge<Int>>>().maximumMatching(in: graph)
            #expect(direct.matchingSize == 2)
        }

        @Test func emptyAndSingleton() {
            for n in 0 ... 1 {
                let graph = InlineGraph(vertices: 0 ..< n) { _ in [Int]() }
                let result = graph.maximumMatching()
                #expect(result.matchingSize == 0)
                #expect(result.unmatchedVertices == Set(0 ..< n))
            }
        }

        @Test func everySixVertexGraphAgreesWithExhaustivePairing() {
            let edges = (0 ..< 6).flatMap { u in ((u + 1) ..< 6).map { v in (u, v) } }
            for mask in 0 ..< (1 << edges.count) {
                var adjacency = [[Int]](repeating: [], count: 6)
                for (i, pair) in edges.enumerated() where mask & (1 << i) != 0 {
                    adjacency[pair.0].append(pair.1)
                }
                let graph = InlineGraph(vertices: 0 ..< 6) { adjacency[$0] }
                let result = graph.maximumMatching()
                let expected = bestSize(remaining: 63, neighbors: adjacency)
                let endpoints = result.matchingEdges.flatMap { [$0.source, $0.destination] }
                guard result.matchingSize == expected, result.treeCount == 6 - expected, Set(endpoints).count == 2 * expected,
                    result.matchingEdges.allSatisfy({ adjacency[$0.source].contains($0.destination) })
                else {
                    Issue.record("Incorrect matching for edge mask \(mask)")
                    return
                }
            }
        }

        // Try leaving the least remaining vertex single and pairing it with each available larger neighbor.
        private func bestSize(remaining: Int, neighbors: [[Int]]) -> Int {
            guard remaining != 0 else { return 0 }
            let u = remaining.trailingZeroBitCount
            let rest = remaining & (remaining - 1)
            var best = bestSize(remaining: rest, neighbors: neighbors)
            for v in neighbors[u] where rest & (1 << v) != 0 {
                best = max(best, 1 + bestSize(remaining: rest ^ (1 << v), neighbors: neighbors))
            }
            return best
        }
    }
#endif
