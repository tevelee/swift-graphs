import Graphs

// The published default and its explicit four-store spelling must remain interchangeable.
private typealias PublishedGraph = StorageBackedAdjacencyList<
    OrderedVertexStorage,
    IndexedEdgeStorage<OrderedEdgeStorage<OrderedVertexStorage.Vertex>>,
    DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
    DictionaryPropertyMap<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>
>

func adjacencyStorage() {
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
    let snapshot: PublishedGraph = graph
    graph.remove(vertex: a)
    precondition(graph.inDegree(of: b) == 0)
    precondition(Array(snapshot.incomingEdges(of: b)) == [edge])
    print("Verified \(#function)")
}
