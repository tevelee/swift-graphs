#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MinimumCutInputTests {
        private final class Input: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
            // Two parallel links separate vertex 0 from a more tightly joined pair.
            let links = [(0, 1), (1, 0), (1, 2), (1, 2), (2, 1), (0, 0)]
            var rows: [Int] = []
            var listings = 0

            func vertices() -> Range<Int> { 0 ..< 3 }
            var vertexCount: Int { 3 }
            var edgeCount: Int { links.count }

            func edges() -> [Int] {
                listings += 1
                return listings == 1 ? [6, 2, 4, 10, 0, 8] : []
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = rows.contains(v)
                rows.append(v)
                let row = (0 ..< 2 * links.count).filter { !repeated && source(of: $0) == v }
                return AnyIterator(row.makeIterator())
            }

            func outDegree(of v: Int) -> Int { (0 ..< 2 * links.count).filter { source(of: $0) == v }.count }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
            func source(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        }

        @Test func bothIncidencesIdentifyEachCutLinkWithoutReopeningRows() throws {
            let graph = Input()
            let cut = try #require(graph.minimumCut(weight: .uniform(1)))
            #expect(cut.cutWeight == 2)
            #expect(cut.cutEdges == [2, 0])
            #expect((0 ..< 12).filter(cut.isCutEdge) == [0, 1, 2, 3])
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2])
        }
    }
#endif
