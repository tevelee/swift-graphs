import Graphs

// A route from a visit is a list of pairs in 0.12.0 and a path later. Each overload reads one of them.
func arrivals<Vertex, Edge>(_ pairs: [(vertex: Vertex, edge: Edge)]) -> [(vertex: Vertex, edge: Edge)] { pairs }
func arrivals<Vertex, Edge>(_ path: GraphPath<Vertex, Edge>?) -> [(vertex: Vertex, edge: Edge)] {
    path?.steps.map { (vertex: $0.destination, edge: $0.edge) } ?? []
}

/// Reads how a search reached a vertex. An optional variable accepts the predecessor of either release.
func searchRoutes() {
    let trails = InlineGraph(edges: [("hut", "lake"), ("lake", "peak")])
    let bfs: BreadthFirstSearch<InlineGraph<String, SimpleEdge<String>>> = .bfs()
    let route = bfs.shortestPath(from: "hut", to: "peak", in: trails)
    let ties = bfs.recordingAllPredecessors().allShortestPaths(from: "hut", to: "peak", in: trails)
    precondition(route?.vertices == ["hut", "lake", "peak"])
    precondition(ties.map(\.vertices) == [["hut", "lake", "peak"]])
    for visit in trails.search(from: "hut", using: .bfs()) where visit.currentVertex != "hut" {
        let edge: SimpleEdge<String>? = visit.predecessorEdge()
        let previous: String? = visit.predecessor(in: trails)
        precondition(edge?.source == previous && edge?.destination == visit.currentVertex)
    }
    let peak = trails.search(from: "hut", using: .dfs()).first { $0.currentVertex == "peak" }!
    precondition(arrivals(peak.path(in: trails)).map(\.vertex) == ["lake", "peak"])
    precondition(arrivals(peak.path(to: "lake", in: trails)).map(\.edge) == [SimpleEdge(source: "hut", destination: "lake")])
    #if !RELEASED_0_12_0
        struct Hike: ShortestPathResult {
            let source = "hut"
            func distance(to vertex: String) -> Cost<Int> {
                switch vertex {
                    case "hut": .finite(0)
                    case "lake": .finite(1)
                    default: .infinite
                }
            }

            func predecessorEdge(of vertex: String) -> SimpleEdge<String>? {
                vertex == "lake" ? SimpleEdge(source: source, destination: vertex) : nil
            }
        }
        let recorded: (String, InlineGraph<String, SimpleEdge<String>>) -> GraphPath<String, SimpleEdge<String>>? = Hike().recordedPath(to:in:)
        precondition(recorded("lake", trails)?.vertices == ["hut", "lake"])
    #endif
    #if !CORE && !RELEASED_0_12_0
        let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
        let first = roads.search(from: 0, using: .dijkstra(weight: .value)).first { _ in true }!
        precondition(first.recordedPath(to: 1, in: roads)?.vertices == [0, 1])
    #endif
    print("Verified \(#function)")
}
