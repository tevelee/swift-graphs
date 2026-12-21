import Graphs
import Testing

struct AdjacencyListStorageTests {
    private struct Stops: VertexStorage {
        var ids: Set<Int> = []
        var next = 0
        var vertexCount: Int { ids.count }
        func vertices() -> Set<Int> { ids }
        func contains(_ vertex: Int) -> Bool { ids.contains(vertex) }
        mutating func addVertex() -> Int {
            ids.insert(next)
            defer { next += 1 }
            return next
        }
        mutating func remove(vertex: Int) { ids.remove(vertex) }
    }

    private enum Name: VertexProperty { static let defaultValue = "" }
    private enum Minutes: EdgeProperty { static let defaultValue = 1 }

    @Test func pairedStoresInferPropertyMapsAndKeepExistingEdges() {
        var stops = Stops()
        let a = stops.addVertex()
        let b = stops.addVertex()
        var edges = OrderedEdgeStorage<Int>()
        let edge = edges.addEdge(from: a, to: b)
        var routes = StorageBackedAdjacencyList(vertexStorage: stops, edgeStorage: edges)
        routes[a][Name.self] = "Home"
        routes[edge][Minutes.self] = 4
        let saved: AdjacencyListWithStores<Stops, OrderedEdgeStorage<Int>> = routes
        #expect(saved[a][Name.self] == "Home")
        #expect(saved[b][Name.self].isEmpty)
        #expect(saved[edge][Minutes.self] == 4)
        #expect(saved.destination(of: edge) == b)
    }

    @Test func aNamedRouteUsesTheSelectedStoresDescriptors() throws {
        typealias Roads = AdjacencyList
        func route(in roads: Roads, from a: Roads.Vertex, to b: Roads.Vertex) -> Roads.Path? {
            roads.shortestPath(from: a, to: b)
        }
        var roads = Roads()
        let home = roads.addVertex()
        let park = roads.addVertex()
        let insertion = roads.addEdge(from: home, to: park)
        let edge: Roads.Edge = try #require(insertion)
        #expect(route(in: roads, from: home, to: park)?.edges == [edge])
    }

    @Test func unqualifiedInitializersStillInferTheDefaultGraph() {
        let first = AdjacencyList()
        let second = AdjacencyListWithEdges()
        let third = StorageBackedAdjacencyList()
        let graphs: [AdjacencyList] = [first, second, third]
        #expect(graphs.allSatisfy { $0.vertexCount == 0 })
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func namedStoresPreserveTheUnderlyingGraphTypes() {
            let rows: AdjacencyListWithEdges<CSREdgeStorage<AdjacencyList.VertexDescriptor>> = AdjacencyList.CSR()
            let slots: AdjacencyListWithEdges<COOEdgeStorage<AdjacencyList.VertexDescriptor>> = AdjacencyList.COO()
            #expect(rows.vertexCount == 0 && slots.edgeCount == 0)

            var graph = AdjacencyList.CSR.Indexed()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.shortestPath(from: a, to: b)?.vertices == [a, b])
            #expect(graph.inDegree(of: b) == 1)
            graph.remove(vertex: b)
            #expect(graph.outDegree(of: a) == 0)
        }

        @Test func indexedBinaryStoragePreservesChildPositions() {
            var tree = AdjacencyList.Binary.Indexed()
            let root = tree.addVertex()
            let leaf = tree.addVertex()
            tree.setRightNeighbor(of: root, to: leaf)
            #expect(tree.leftNeighbor(of: root) == nil)
            #expect(tree.rightNeighbor(of: root) == leaf)
        }
    #endif
}
