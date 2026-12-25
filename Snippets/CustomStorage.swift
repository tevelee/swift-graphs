import Graphs

/// Gives the number of a removed vertex to the next one, so that numbers stay small enough to index an array.
struct ReusedNumbers: VertexStorage {
    private var isUsed: [Bool] = []
    private var free: [Int] = []

    var vertexCount: Int { isUsed.count - free.count }

    mutating func addVertex() -> Int {
        guard let vertex = free.popLast() else {
            isUsed.append(true)
            return isUsed.count - 1
        }
        isUsed[vertex] = true
        return vertex
    }

    mutating func remove(vertex: Int) {
        guard contains(vertex) else { return }
        isUsed[vertex] = false
        free.append(vertex)
    }

    func contains(_ vertex: Int) -> Bool {
        isUsed.indices.contains(vertex) && isUsed[vertex]
    }

    func vertices() -> [Int] {
        isUsed.indices.filter { isUsed[$0] }
    }
}

var stops = AdjacencyListWithStores(
    vertexStorage: ReusedNumbers(),
    edgeStorage: OrderedEdgeStorage<Int>().indexed()
)
let depot = stops.addVertex()
let market = stops.addVertex()
let harbor = stops.addVertex()
stops.addEdge(from: depot, to: market)
stops.addEdge(from: market, to: harbor)

if let route = stops.shortestPath(from: depot, to: harbor, using: .bfs()) {
    print(route.vertices)  // [0, 1, 2]
}

stops.remove(vertex: market)
let airport = stops.addVertex()
print(airport, stops.vertices(), stops.edgeCount)  // 1 [0, 1, 2] 0
// snippet.hide
precondition(depot == 0 && market == 1 && harbor == 2 && airport == 1)
precondition(stops.vertices() == [0, 1, 2] && stops.vertexCount == 3 && stops.edgeCount == 0)
precondition(stops.shortestPath(from: depot, to: harbor, using: .bfs()) == nil)
