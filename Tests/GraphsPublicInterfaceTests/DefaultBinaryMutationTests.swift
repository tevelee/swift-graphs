#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import Graphs
    import Testing

    struct DefaultBinaryMutationTests {
        // Expose only ordinary insertion, which fills the left position first.
        private struct LeftFirst: MutableBinaryIncidenceGraph {
            typealias VertexDescriptor = OrderedVertexStorage.Vertex
            typealias EdgeDescriptor = BinaryEdgeStore<VertexDescriptor>.Edge
            var graph = StorageBackedAdjacencyList(edgeStorage: BinaryEdgeStore())

            func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { graph.leftEdge(of: vertex) }
            func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { graph.rightEdge(of: vertex) }
            func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { Array(graph.outgoingEdges(of: vertex)) }
            func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { graph.destination(of: edge) }
            func source(of edge: EdgeDescriptor) -> VertexDescriptor? { graph.source(of: edge) }
            mutating func addVertex() -> VertexDescriptor { graph.addVertex() }
            mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
                graph.addEdge(from: source, to: destination)
            }
            mutating func remove(vertex: VertexDescriptor) { graph.remove(vertex: vertex) }
            mutating func remove(edge: EdgeDescriptor) { graph.remove(edge: edge) }
        }

        @Test func theDefaultRightSetterCannotFillAnEmptyLeftPosition() throws {
            var graph = LeftFirst()
            let root = graph.addVertex()
            let left = graph.addVertex()
            let right = graph.addVertex()
            let rejected = graph.setRightNeighbor(of: root, to: right)
            #expect(rejected == nil)
            #expect(graph.outDegree(of: root) == 0)

            let first = graph.setLeftNeighbor(of: root, to: left)
            let leftEdge = try #require(first)
            let second = graph.setRightNeighbor(of: root, to: right)
            let rightEdge = try #require(second)
            #expect(graph.leftNeighbor(of: root) == left)
            #expect(graph.rightNeighbor(of: root) == right)

            graph.remove(edge: leftEdge)
            let replacement = graph.setRightNeighbor(of: root, to: left)
            #expect(replacement == nil)
            #expect(graph.leftEdge(of: root) == nil)
            #expect(graph.rightEdge(of: root) == rightEdge)
        }
    }
#endif
