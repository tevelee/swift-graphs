#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct PrimIncidenceTests {
        private final class Input: UndirectedIncidenceGraph, VertexListGraph {
            // The higher-cost parallel link appears first in both rows.
            let links = [(0, 1, 5), (1, 0, 2), (1, 2, 1), (2, 2, 0), (3, 4, 3)]
            var identityReads = 0
            var rows: [Int] = []
            var vertexCount: Int { 6 }
            func vertices() -> Range<Int> { 0 ..< vertexCount }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = rows.contains(v)
                rows.append(v)
                let row = (0 ..< 2 * links.count).filter { !repeated && source(of: $0) == v }
                return AnyIterator(row.makeIterator())
            }

            func outDegree(of v: Int) -> Int { (0 ..< 2 * links.count).filter { source(of: $0) == v }.count }
            func source(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
            func edgeIdentity(of edge: Int) -> Int {
                identityReads += 1
                return edge / 2
            }
            var cost: CostDefinition<Input, Int> { .init { edge, graph in graph.links[edge / 2].2 } }
        }

        @Test func lazySelectionLeavesTheNextRowUnopenedAndSkipsMembershipWork() {
            let input = Input()
            let edges = input.spanningTreeEdges(using: .prim(weight: input.cost))
            #expect(input.rows.isEmpty)
            #expect(Array(edges.prefix(2)) == [3, 4])
            #expect(input.rows == [0, 1])
            #expect(input.identityReads == 0)
        }

        @Test func forestRetainsReverseIncidencesWithoutReopeningRows() {
            let input = Input()
            let forest = input.minimumSpanningForest(using: .prim(weight: input.cost))
            #expect(forest.totalWeight == 6)
            #expect(forest.edges() == [3, 4, 8])
            #expect((0 ..< 10).filter(forest.contains(edge:)) == [2, 3, 4, 5, 8, 9])
            #expect(forest.edge(from: 1, to: 0) == 2)
            #expect(forest.incomingEdges(of: 1).sorted() == [3, 5])
            #expect(forest.outgoingEdges(of: 1).sorted() == [2, 4])
            #expect(input.rows.sorted() == Array(0 ..< 6))
        }

        @Test func componentStartingAtTheOtherEndUsesTheSameLinks() throws {
            let input = Input()
            let tree = try #require(input.minimumSpanningTree(using: .prim(weight: input.cost, startVertex: 2)))
            #expect(tree.edges() == [5, 2])
            #expect(tree.totalWeight == 3)
            #expect(tree.edge(from: 0, to: 1) == 3)
            #expect(tree.edge(from: 1, to: 2) == 4)
            #expect(input.rows == [2, 1, 0])
        }
    }
#endif
