#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct PrimEdgeTests {
        private struct Link {
            let id: Int
            let from: Int
            let to: Int
            let price: () -> Int

            var reversed: Self { Link(id: id, from: to, to: from, price: price) }
        }

        private struct Network: IncidenceGraph, VertexListGraph, EdgeValuedGraph {
            let links: [Link] = [
                Link(id: 0, from: 1, to: 0, price: { 8 }),
                Link(id: 1, from: 1, to: 0, price: { 2 }),
                Link(id: 2, from: 1, to: 2, price: { 1 }),
                Link(id: 3, from: 2, to: 0, price: { 4 }),
            ]

            func vertices() -> Range<Int> { 0 ..< 4 }
            func outgoingEdges(of vertex: Int) -> [Link] { links.filter { $0.from == vertex } }
            func source(of edge: Link) -> Int? { edge.from }
            func destination(of edge: Link) -> Int? { edge.to }
            subscript(edge: Link) -> Int { edge.price() }
        }

        @Test func selectionKeepsTheOriginalParallelEdge() throws {
            let graph = Network()
            var accepted: [Int] = []
            let forest = graph.minimumSpanningForest(
                using: .prim().observing { event in
                    if case .edgeAdded(let link, _) = event { accepted.append(link.id) }
                }
            )
            #expect(forest.vertexCount == 4)
            #expect(forest.totalWeight == 3)
            #expect(accepted == [1, 2])
            #expect(forest.edges().map(\.id) == accepted)
            #expect(forest.edge(from: 1, to: 0)?.id == 1)
            #expect(forest.edge(from: 0, to: 1) == nil)
            #expect(forest.destination(of: graph.links[3]) == nil)
            #expect(graph.minimumSpanningTree(using: .prim()) == nil)

            let tree = try #require(graph.minimumSpanningTree(using: .prim(weight: .edge { $0.price() }, startVertex: 2)))
            #expect(tree.edges().map(\.id) == [2, 1])
            #expect(tree.totalWeight == 3)
            let stream = graph.spanningTreeEdges(using: .prim().startingAt(2))
            #expect(stream.map(\.id) == [2, 1])
        }

        private struct TwoWay: UndirectedIncidenceGraph, VertexListGraph {
            let network = Network()
            func vertices() -> Range<Int> { network.vertices() }
            func outgoingEdges(of vertex: Int) -> [Link] {
                network.outgoingEdges(of: vertex) + network.links.filter { $0.to == vertex }.map(\.reversed)
            }
            func source(of edge: Link) -> Int? { edge.from }
            func destination(of edge: Link) -> Int? { edge.to }
            func edgeIdentity(of edge: Link) -> Int { edge.id }
        }

        @Test func reverseIncidencesUseTheLinkIdentity() {
            let graph = TwoWay()
            let forest = graph.minimumSpanningForest(using: .prim(weight: .edge { $0.price() }))
            #expect(forest.edge(from: 0, to: 1)?.id == 1)
            #expect(forest.edge(from: 1, to: 0)?.id == 1)
            #expect(forest.source(of: graph.network.links[0]) == nil)
            #expect(forest.source(of: graph.network.links[1]) == 1)
            #expect(forest.source(of: graph.network.links[1].reversed) == 0)
        }
    }
#endif
