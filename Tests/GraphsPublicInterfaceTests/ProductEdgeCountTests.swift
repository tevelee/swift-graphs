#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductEdgeCountTests {
        // Each endpoint has a representable degree even when the total
        // number of oriented incidences exceeds Int.max.
        private struct ParallelEdges: BidirectionalGraph, VertexListGraph, EdgeListGraph {
            let edgeCount: Int
            func vertices() -> Range<Int> { 0 ..< 2 }
            func edges() -> Range<Int> { 0 ..< edgeCount }
            func outgoingEdges(of vertex: Int) -> Range<Int> { vertex == 0 ? edges() : 0 ..< 0 }
            func incomingEdges(of vertex: Int) -> Range<Int> { vertex == 1 ? edges() : 0 ..< 0 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 1 }
        }

        @Test func emptyProductsHaveNoEdgesInEitherFactorOrder() {
            let large = ParallelEdges(edgeCount: .max).undirected()
            let empty = InlineGraph<Int, SimpleEdge<Int>>()
            #expect(large.cartesianProduct(with: empty).edgeCount == 0)
            #expect(empty.cartesianProduct(with: large).edgeCount == 0)
            #expect(large.strongProduct(with: empty).edgeCount == 0)
            #expect(empty.strongProduct(with: large).edgeCount == 0)
            #expect(large.lexicographicProduct(with: empty).edgeCount == 0)
            #expect(empty.lexicographicProduct(with: large).edgeCount == 0)
        }

        @Test func tensorProductWithVerticesButNoSimultaneousMoves() {
            let large = ParallelEdges(edgeCount: .max).undirected()
            let isolated = ParallelEdges(edgeCount: 0)
            let product = large.tensorProduct(with: isolated)
            #expect(product.vertexCount == 4)
            #expect(product.edgeCount == 0)
            #expect(isolated.tensorProduct(with: large).edgeCount == 0)
        }

        @Test func nonemptyProductsCountBothOrientationsNearTheLimit() {
            let large = ParallelEdges(edgeCount: Int.max / 2).undirected()
            let single = InlineGraph<Int, SimpleEdge<Int>>(vertices: [0], edges: [])
            #expect(large.cartesianProduct(with: single).edgeCount == Int.max - 1)
            #expect(large.strongProduct(with: single).edgeCount == Int.max - 1)
            #expect(large.lexicographicProduct(with: single).edgeCount == Int.max - 1)
            #expect(large.tensorProduct(with: ParallelEdges(edgeCount: 1)).edgeCount == Int.max - 1)
        }
    }
#endif
