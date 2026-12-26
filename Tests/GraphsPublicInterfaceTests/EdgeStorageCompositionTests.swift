import Graphs
import Testing

private struct ArrayEdgeStore: EdgeStorage {
    typealias Vertex = OrderedVertexStorage.Vertex
    typealias Edge = Int
    private var rows: [(edge: Edge, source: Vertex, destination: Vertex)] = []
    final class Reads {
        var endpoints = 0
        var listings = 0
    }

    let reads = Reads()
    private var retired: [Edge] = []

    mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
        let edge = retired.popLast() ?? rows.count
        rows.append((edge, source, destination))
        return EdgeInsertion(edge: edge)
    }

    mutating func remove(edge: Edge) {
        guard let index = rows.firstIndex(where: { $0.edge == edge }) else { return }
        retired.append(rows.remove(at: index).edge)
    }

    func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
        reads.endpoints += 1
        return rows.first { $0.edge == edge }.map { ($0.source, $0.destination) }
    }

    var edgeCount: Int { rows.count }
    func edges() -> [Edge] {
        reads.listings += 1
        return rows.map(\.edge)
    }
    func outgoingEdges(of vertex: Vertex) -> [Edge] { rows.filter { $0.source == vertex }.map(\.edge) }
    func incomingEdges(of vertex: Vertex) -> ArraySlice<Edge> { rows.filter { $0.destination == vertex }.map(\.edge)[...] }
    func outDegree(of vertex: Vertex) -> Int { outgoingEdges(of: vertex).count }
    func inDegree(of vertex: Vertex) -> Int { incomingEdges(of: vertex).count }
}

struct EdgeStorageCompositionTests {
    @Test func insertingParallelEdgesNeedsNoLookupOfPriorEdges() {
        let storage = ArrayEdgeStore()
        var graph = AdjacencyList.with(edges: storage)
        let a = graph.addVertex()
        let b = graph.addVertex()
        for _ in 0 ..< 1_000 { graph.addEdge(from: a, to: b) }
        #expect(graph.edgeCount == 1_000)
        #expect(storage.reads.listings == 0)
        #expect(storage.reads.endpoints == 0)
    }

    @Test func genericClientsCanReturnEachIncidenceSequenceWithoutConvertingIt() {
        func outgoing<S: EdgeStorage>(_ store: S, at vertex: S.Vertex) -> S.OutgoingEdges {
            store.outgoingEdges(of: vertex)
        }
        func incoming<S: EdgeStorage>(_ store: S, at vertex: S.Vertex) -> S.IncomingEdges {
            store.incomingEdges(of: vertex)
        }

        var vertices = OrderedVertexStorage()
        let a = vertices.addVertex()
        let b = vertices.addVertex()
        var store = ArrayEdgeStore()
        let edge = store.addEdge(from: a, to: b)
        let fromA: [Int] = outgoing(store, at: a)
        let toB: ArraySlice<Int> = incoming(store, at: b)
        #expect(fromA == [edge])
        #expect(Array(toB) == fromA)
        #expect(Array(incoming(store.indexed(), at: b)) == fromA)
    }

    @Test func cachedAndUncachedClientStoresPreserveOrderAndReusedDescriptors() throws {
        func exercise<S: EdgeStorage<OrderedVertexStorage.Vertex>>(_ storage: S) throws where S.Edge == Int {
            var graph = StorageBackedAdjacencyList(edgeStorage: storage)
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let one = graph.addEdge(from: a, to: b)
            let two = graph.addEdge(from: a, to: b)
            let first = try #require(one)
            let second = try #require(two)
            #expect(Array(graph.outgoingEdges(of: a)) == [first, second])
            #expect(Array(graph.incomingEdges(of: b)) == [first, second])

            graph.remove(edge: first)
            let replacement = graph.addEdge(from: c, to: b)
            #expect(replacement == first)
            #expect(Array(graph.edges()) == [second, first])
            #expect(Array(graph.outgoingEdges(of: a)) == [second])
            #expect(Array(graph.incomingEdges(of: b)) == [second, first])
            #expect(graph.source(of: first) == c)
            graph.remove(vertex: b)
            #expect(graph.edgeCount == 0)
            #expect(graph.outDegree(of: c) == 0)
        }

        try exercise(ArrayEdgeStore())
        try exercise(ArrayEdgeStore().indexed())
    }

    @Test func retiringCachedVerticesPreservesSurvivingRowsAndSnapshots() {
        var store = OrderedEdgeStorage<Int>().indexed()
        let loops = (0 ..< 128).map { store.addEdge(from: $0, to: $0) }
        let first = store.addEdge(from: 127, to: 125)
        let second = store.addEdge(from: 127, to: 125)
        let snapshot = store

        for vertex in stride(from: 0, to: 128, by: 2) {
            store.remove(edge: loops[vertex])
            store.removeIsolatedVertex(vertex)
        }
        let replacement = store.addEdge(from: 0, to: 125)
        #expect(Array(store.outgoingEdges(of: 127)) == [loops[127], first, second])
        #expect(Array(store.incomingEdges(of: 125)) == [loops[125], first, second, replacement])
        #expect(Array(store.outgoingEdges(of: 0)) == [replacement])
        #expect(store.incomingEdges(of: 0).isEmpty)
        #expect(Array(snapshot.outgoingEdges(of: 0)) == [loops[0]])
        #expect(Array(snapshot.incomingEdges(of: 125)) == [loops[125], first, second])
    }

    @Test func aCacheUsesTheArrayFromAPrepopulatedStoreAndBuildsItsOwnBuckets() {
        var vertices = OrderedVertexStorage()
        let a = vertices.addVertex()
        let b = vertices.addVertex()
        var storage = ArrayEdgeStore()
        let first = storage.addEdge(from: a, to: b)
        let loop = storage.addEdge(from: b, to: b)
        let cached = storage.indexed()
        let all: [Int] = cached.edges()
        #expect(all == [first, loop])
        #expect(Array(cached.incomingEdges(of: b)) == all)
        #expect(Array(cached.outgoingEdges(of: b)) == [loop])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func bipartiteGraphForwardsTheStoresOwnIncidenceTypes() {
            var graph = BipartiteAdjacencyList.with(edges: ArrayEdgeStore())
            let left = graph.addVertex(to: .left)
            let right = graph.addVertex(to: .right)
            graph.addEdge(from: left, to: right)
            let outgoing: [Int] = graph.outgoingEdges(of: left)
            let incoming: ArraySlice<Int> = graph.incomingEdges(of: right)
            #expect(outgoing == [0])
            #expect(Array(incoming) == outgoing)
        }
    #endif
}
