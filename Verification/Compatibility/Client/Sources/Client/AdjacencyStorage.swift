import Graphs

// The published default and its explicit four-store spelling must remain interchangeable.
private typealias PublishedGraph = StorageBackedAdjacencyList<
    OrderedVertexStorage,
    IndexedEdgeStorage<OrderedEdgeStorage<OrderedVertexStorage.Vertex>>,
    DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
    DictionaryPropertyMap<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>
>

func adjacencyStorage() {
    var store = ClientStore()
    let original = store.addEdge(from: 0, to: 1)
    let report = store.addEdgeWithChanges(from: 0, to: 1)
    precondition(report.removedEdges.first?.edge == original && store.edgeCount == 1)

    func make<Store: EdgeStorage>(
        _ store: Store
    ) -> StorageBackedAdjacencyList<
        OrderedVertexStorage, Store,
        DictionaryPropertyMap<Store.Vertex, VertexPropertyValues>,
        DictionaryPropertyMap<Store.Edge, EdgePropertyValues>
    > where Store.Vertex == OrderedVertexStorage.Vertex {
        StorageBackedAdjacencyList(edgeStorage: store)
    }

    var graph: AdjacencyList = make(IndexedEdgeStorage(base: OrderedEdgeStorage()))
    let a = graph.addVertex()
    let b = graph.addVertex()
    let edge = graph.addEdge(from: a, to: b)!
    func shared<T: Sendable>(_ value: T) -> T { value }
    func label<P: VertexProperty>(_ property: P.Type) -> P.Value where P.Value: Sendable {
        shared(graph[a][property])
    }
    graph[a][PredecessorEdgeProperty<Int>.self] = 7
    precondition(label(PredecessorEdgeProperty<Int>.self) == 7)
    let topology = shared(graph.snapshot())
    let snapshot: PublishedGraph = graph
    graph.remove(vertex: a)
    precondition(topology.destination(of: edge) == b)
    precondition(graph.inDegree(of: b) == 0)
    precondition(Array(snapshot.incomingEdges(of: b)) == [edge])
    print("Verified \(#function)")
}

// Older releases require the descriptor-only witness as well.
private struct ClientStore: EdgeStorage {
    typealias Vertex = Int
    typealias Edge = SimpleEdge<Int>
    private var rows: [Edge] = []

    mutating func addEdge(from source: Int, to destination: Int) -> Edge {
        addEdgeWithChanges(from: source, to: destination).edge
    }

    mutating func addEdgeWithChanges(from source: Int, to destination: Int) -> EdgeInsertion<Int, Edge> {
        let edge = Edge(source: source, destination: destination)
        let removed = rows.contains(edge) ? [(edge, source, destination)] : []
        if removed.isEmpty { rows.append(edge) }
        return EdgeInsertion(edge: edge, removedEdges: removed)
    }

    mutating func remove(edge: Edge) { rows.removeAll { $0 == edge } }
    func endpoints(of edge: Edge) -> (source: Int, destination: Int)? {
        rows.contains(edge) ? (edge.source, edge.destination) : nil
    }
    var edgeCount: Int { rows.count }
    func edges() -> [Edge] { rows }
    func outgoingEdges(of vertex: Int) -> [Edge] { rows.filter { $0.source == vertex } }
    func incomingEdges(of vertex: Int) -> [Edge] { rows.filter { $0.destination == vertex } }
    func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    func inDegree(of vertex: Int) -> Int { incomingEdges(of: vertex).count }
}
