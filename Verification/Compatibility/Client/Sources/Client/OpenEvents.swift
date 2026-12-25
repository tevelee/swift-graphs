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

    #if FULL
        var tried = 0
        let pairs = VF2Isomorphism<Network>.EventCases.mappingTried
        let other = Network(edges: [(2, 3)])
        let matched = Network(edges: [(0, 1)]).isIsomorphic(to: other, using: .vf2().observing(pairs) { _ in tried += 1 })
        precondition(matched && tried > 0)
    #endif
    print("Verified \(#function)")
}
