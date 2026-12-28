import Graphs
import Testing

struct DescriptorIndexTests {
    @Test func sparseVerticesSharePositionsAcrossSearches() {
        let graph = LazyIncidenceGraph { (v: Int) in v == 90 ? [12] : [] }.withVertices([90, 12, 72])
        let index = graph.vertexIndex()
        #expect(graph.vertices().map(index) == [0, 1, 2])
        #expect(index[0] == nil)
        #expect(index.descriptors[1] == 12)
        let empty = index.map(repeating: Int?.none)
        var forward = empty
        graph.unweightedDistances(from: 90, storingIn: &forward)
        var backward = empty
        graph.indexingIncomingEdges().reversed().unweightedDistances(from: 12, storingIn: &backward)
        #expect(forward[12] == 1 && backward[12] == 0 && empty[12] == nil)
        #expect(graph.vertices().grouped(by: forward)[nil] == [72])
    }

    @Test func parallelEdgesHaveIndependentSlotsAndGroupByValue() {
        let graph = WeightedGraph<String, Int> {
            ("a", "b", 7)
            ("a", "b", 3)
            ("b", "c", 7)
        }
        let edges = graph.edges()
        let index = graph.edgeIndex()
        var loads = index.map(repeating: 0)
        loads[edges[0]] = 5
        #expect(edges.map(loads) == [5, 0, 0])
        var reads = 0
        let byCost = edges.grouped(
            by: graph.edgeMap { edge -> Int in
                reads += 1
                return graph[edge]
            }
        )
        #expect(byCost[7] == [edges[0], edges[2]])
        #expect(byCost[3] == [edges[1]])
        #expect(reads == 3)
    }

    @Test func removedVerticesAndEdgesLeaveNoHolesInTheIndex() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: c)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: c, to: a)
        let before = graph.edges()
        let first = before[0]
        let deleted = before[1]
        let last = before[2]
        graph.remove(vertex: b)

        let vertices = graph.vertexIndex()
        let edges = graph.edgeIndex()
        #expect(vertices.descriptors == [a, c])
        #expect(vertices[a] == 0 && vertices[b] == nil && vertices[c] == 1)
        #expect(edges.descriptors == [first, last])
        #expect(edges[first] == 0 && edges[deleted] == nil && edges[last] == 1)
        var loads = edges.map(repeating: 0)
        loads[last] = 4
        #expect(loads[first] == 0 && loads[last] == 4)
    }

    @Test func equalDescriptorsShareASlotButGroupingPreservesOccurrences() {
        let graph = InlineGraph(edges: [(7, 8), (7, 8), (8, 9)])
        let index = graph.edgeIndex()
        #expect(index.descriptors.count == 2)
        #expect(graph.edges().map(index) == [0, 0, 1])
        #expect(graph.edges().grouped(by: index)[0]?.count == 2)
        let empty = WeightedGraph<String, Int>()
        #expect(empty.edgeIndex().descriptors.isEmpty)
        #expect(empty.vertexIndex().descriptors.isEmpty)
    }
}

@Test func orderingAndDescriptorIndexAgreeOnSparseVertexPositions() {
    let vertices = [90, -8, 41, 12]
    let graph = LazyIncidenceGraph { (v: Int) in v == 90 ? [12, 12] : [] }.withVertices(vertices)
    let index = graph.vertexIndex()
    let order = VertexOrdering(orderedVertices: vertices)
    #expect(order.vertexPositions == [90: 0, -8: 1, 41: 2, 12: 3])
    for vertex in vertices {
        #expect(order.position(of: vertex) == index[vertex])
    }
    #expect(order.position(of: 0) == nil)
}

@Test func orderingRetainsRepeatedVisitsAndIndexesTheirFirstPosition() {
    let visits = [90, -8, 90, 41, 12, -8]
    let order = VertexOrdering(orderedVertices: visits)
    #expect(order.orderedVertices == visits)
    #expect(order.vertexPositions == [90: 0, -8: 1, 41: 3, 12: 4])
    for (position, vertex) in visits.enumerated() {
        #expect(order.vertex(at: position) == vertex)
        #expect(order.position(of: vertex) == visits.firstIndex(of: vertex))
    }
    #expect(order.position(of: 0) == nil)
    #expect(order.vertex(at: visits.count) == nil)
}
