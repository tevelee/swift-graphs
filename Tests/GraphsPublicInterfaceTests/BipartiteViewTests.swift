import Graphs
import Testing

struct BipartiteViewTests {
    private enum Capacity: EdgeProperty { static let defaultValue = 0 }
    private enum Name: VertexProperty { static let defaultValue = "" }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
        @Test func completeBipartiteGraphsPreserveTheirDeclaredIsolates() {
            let rightOnly = CompleteBipartiteGraph(leftCount: 0, rightCount: 3)
            #expect(Array(rightOnly.allVertices()) == [0, 1, 2])
            #expect(rightOnly.leftPartition().isEmpty)
            #expect(rightOnly.rightPartition() == 0 ..< 3)
            #expect(rightOnly.partition(of: 0) == .right)
            #expect(rightOnly.partition(of: -1) == nil)
            #expect(rightOnly.partition(of: 3) == nil)
            let leftOnly = CompleteBipartiteGraph(leftCount: 3, rightCount: 0)
            #expect(leftOnly.leftPartition() == 0 ..< 3)
            #expect(leftOnly.rightPartition().isEmpty)
            #expect(Array(leftOnly.allVertices()) == [0, 1, 2])
            let graph = CompleteBipartiteGraph(leftCount: 2, rightCount: 3)
            #expect(graph.partition(of: 1) == .left)
            #expect(graph.partition(of: 2) == .right)
            #expect(Array(graph.allVertices()) == Array(graph.vertices()))
            #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
                #expect(graph.maximumMatching().matchingEdges.count == 2)
                #expect(rightOnly.maximumMatching().unmatchedRightVertices == [0, 1, 2])
                #expect(leftOnly.maximumMatching().unmatchedLeftVertices == [0, 1, 2])
            #endif
        }
    #endif

    @Test func incomingFirstAndIsolatedVerticesHaveConsistentPartitions() throws {
        var graph = AdjacencyList()
        let slot = graph.addVertex()
        let worker = graph.addVertex { $0[Name.self] = "Alice" }
        let isolate = graph.addVertex()
        let inserted = graph.addEdge(from: worker, to: slot) { $0[Capacity.self] = 2 }
        let eligibility = try #require(inserted)
        let view = try #require(graph.bipartiteView())
        #expect(Array(view.leftPartition()) == [slot, isolate])
        #expect(Array(view.rightPartition()) == [worker])
        let vertices = view.allVertices()
        #expect(Array(vertices.prefix(1)) == [slot])
        #expect(Array(vertices) == [slot, isolate, worker])
        #expect(view.partition(of: worker) == .right)
        #expect(graph.bipartition()?.left == [slot, isolate])
        #expect(Array(view.outgoingEdges(of: worker)) == [eligibility])
        #expect(view.source(of: eligibility) == worker && view.destination(of: eligibility) == slot)
        #expect(Array(view.incomingEdges(of: slot)) == [eligibility])
        #expect(Array(view.edges()) == [eligibility] && view.edgeCount == 1)
        #expect(view[worker][Name.self] == "Alice" && view[eligibility][Capacity.self] == 2)
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            let result = view.maximumMatching()
            #expect(result.matchingEdges == [eligibility])
            #expect(result.partner(of: slot) == worker && result.partner(of: worker) == slot)
            #expect(result.unmatchedVertices == [isolate])
        #endif
    }

    @Test func parallelAndReciprocalEdgesKeepTheirOriginalIncidences() throws {
        let graph = InlineGraph(edges: [(1, 0), (1, 0), (0, 1)])
        let view = try #require(graph.bipartiteView())
        #expect(Array(view.adjacentVertices(of: 1)) == [0, 0])
        #expect(view.outDegree(of: 1) == 2)
        #expect(view.outDegree(of: 0) == 1)
        #expect(Array(view.outgoingEdges(of: 1)) == graph.outgoingEdges(of: 1))
        #expect(view.partition(of: 99) == nil)
    }

    @Test func viewsForwardEdgeLookupAndUndirectedIdentity() throws {
        var graph = AdjacencyMatrix()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let inserted = graph.addEdge(from: a, to: b)
        let edge = try #require(inserted)
        let directed = try #require(BipartiteGraphView(graph))
        #expect(directed.edge(from: a, to: b) == edge)
        #expect(directed.edge(from: b, to: a) == nil)

        let undirected = try #require(graph.undirected().bipartiteView())
        let incoming = Array(undirected.outgoingEdges(of: b))
        #expect(incoming.count == 1)
        #expect(incoming.map { undirected.edgeIdentity(of: $0) } == [edge])
    }

    @Test func validityIgnoresEdgeDirectionAndRejectsAnOddCycleOrLoop() {
        let incomingFirst = InlineGraph(vertices: [0, 1]) { $0 == 1 ? [0] : [] }
        #expect(incomingFirst.bipartiteView()?.partition(of: 1) == .right)
        #expect(incomingFirst.isBipartite())
        #expect(InlineGraph(edges: [(1, 1)]).bipartiteView() == nil)
        #expect(InlineGraph(edges: [(0, 1), (2, 1), (2, 0)]).bipartiteView() == nil)
        #expect(AdjacencyList().bipartiteView()?.vertexCount == 0)
    }
}
