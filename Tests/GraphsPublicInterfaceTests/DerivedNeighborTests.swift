#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct DerivedNeighborTests {
        private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> G.AdjacentVertices {
            graph.adjacentVertices(of: vertex)
        }

        @Test func productsPreserveTheOrderAndMultiplicityOfSteps() {
            let left = InlineGraph(edges: [(0, 1), (0, 1), (0, 0)])
            let right = InlineGraph(edges: [(0, 2), (0, 1)])
            func check<G: AdjacencyGraph & IncidenceGraph>(_ product: G) where G.VertexDescriptor == Pair<Int, Int> {
                let start = Pair(0, 0)
                let expected = Array(product.successors(of: start))
                #expect(expected.count > Set(expected).count)
                #expect(Array(neighbors(product, of: start)) == expected)
                #expect(Array(neighbors(product.filterVertices { _ in true }, of: start)) == expected)
            }
            check(left.cartesianProduct(with: right))
            check(left.tensorProduct(with: right))
            check(left.strongProduct(with: right))
            check(left.lexicographicProduct(with: right))
        }

        @Test func stateTransitionsRunOnlyThroughTheRequestedNeighbor() {
            let rooms = InlineGraph(edges: [(0, 1), (0, 2), (0, 3)])
            var attempts: [Int] = []
            let expanded = rooms.expanded(initialState: 5) { state, edge in
                attempts.append(edge.destination)
                return edge.destination == 1 ? nil : state - 1
            }
            let options = neighbors(expanded, of: expanded.start(at: 0))
            #expect(attempts.isEmpty)
            var cursor = options.makeIterator()
            let next = cursor.next()
            #expect(next?.vertex == 2 && next?.state == 4)
            #expect(attempts == [1, 2])
            #expect(cursor.next()?.vertex == 3)
            #expect(attempts == [1, 2, 3])
        }

        private final class Listed: VertexListGraph, EdgeLookupGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>
            var calls: [Int] = []
            var listings = 0

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator([3, 1, 3, 0, 2, 2, 4].makeIterator())
            }

            var vertexCount: Int { 5 }

            func edge(from source: Int, to destination: Int) -> EdgeDescriptor? {
                calls.append(destination)
                return destination == 3 ? .init(source: source, destination: destination) : nil
            }
        }

        @Test func missingNeighborsResumeASingleVertexListing() {
            let base = Listed()
            let options = neighbors(base.complement(), of: 0)
            #expect(base.listings == 0 && base.calls.isEmpty)
            var cursor = options.makeIterator()
            #expect(cursor.next() == 1)
            #expect(base.calls == [3, 1])
            #expect(Array(IteratorSequence(cursor)) == [2, 4])
            #expect(base.calls == [3, 1, 2, 4] && base.listings == 1)
        }
    }
#endif
