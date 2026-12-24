import Graphs

/// Switches over every current event and leaves room for later ones.
func openEvents() {
    typealias Network = InlineGraph<Int, SimpleEdge<Int>>
    func label(_ event: BreadthFirstSearch<Network>.Event) -> String {
        switch event {
            case .vertexDiscovered: return "discovered"
            case .vertexExamined: return "examined"
            case .edgeExamined, .treeEdgeTraversed, .nonTreeEdgeTraversed: return "edge"
            case .grayTargetEdgeTraversed, .blackTargetEdgeTraversed: return "edge"
            case .vertexFinished: return "finished"
            @unknown default: return "new"
        }
    }

    var labels: [String] = []
    let route = Network(edges: [(0, 1)]).shortestPath(from: 0, to: 1, using: .bfs().observing { labels.append(label($0)) })
    precondition(route?.vertices == [0, 1])
    precondition(labels.contains("discovered") && !labels.contains("new"))
    print("Verified \(#function)")
}
