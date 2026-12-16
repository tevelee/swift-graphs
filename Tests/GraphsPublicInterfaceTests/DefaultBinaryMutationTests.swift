#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import Graphs
    import Testing

    struct DefaultBinaryMutationTests {
        // Expose only ordinary insertion, which fills the left position first.
        private struct LeftFirst: MutableBinaryIncidenceGraph {
            typealias VertexDescriptor = OrderedVertexStorage.Vertex
            typealias EdgeDescriptor = BinaryEdgeStore<VertexDescriptor>.Edge
            var base = StorageBackedAdjacencyList(edgeStorage: BinaryEdgeStore())

            func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }
            func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
            func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { Array(base.outgoingEdges(of: vertex)) }
            func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
            func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
            mutating func addVertex() -> VertexDescriptor { base.addVertex() }
            mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
                base.addEdge(from: source, to: destination)
            }
            mutating func remove(vertex: VertexDescriptor) { base.remove(vertex: vertex) }
            mutating func remove(edge: EdgeDescriptor) { base.remove(edge: edge) }
        }

        private enum Label: EdgeProperty { static let defaultValue = "" }

        @Test(arguments: [BinaryChildPosition.left, .right])
        func rejectedReplacementsPreserveBothEdges(_ position: BinaryChildPosition) throws {
            var graph = LeftFirst()
            let root = graph.addVertex()
            let left = graph.addVertex()
            let right = graph.addVertex()
            let live = graph.addVertex()
            let removed = graph.addVertex()
            graph.remove(vertex: removed)
            let first = graph.setLeftNeighbor(of: root, to: left)
            let second = graph.setRightNeighbor(of: root, to: right)
            let leftEdge = try #require(first)
            let rightEdge = try #require(second)
            graph.base[leftEdge][Label.self] = "left"
            graph.base[rightEdge][Label.self] = "right"

            for child in [removed, live] {
                let rejected =
                    position == .left
                    ? graph.setLeftNeighbor(of: root, to: child)
                    : graph.setRightNeighbor(of: root, to: child)
                #expect(rejected == nil)
                #expect(graph.leftEdge(of: root) == leftEdge)
                #expect(graph.rightEdge(of: root) == rightEdge)
                #expect(graph.base[leftEdge][Label.self] == "left")
                #expect(graph.base[rightEdge][Label.self] == "right")
                #expect(graph.base.inDegree(of: left) == 1)
                #expect(graph.base.inDegree(of: right) == 1)
                #expect(graph.base.edgeCount == 2)
            }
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
