// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    struct Train: EdgeProtocol {
        let source, destination: String
        let minutes: Int
    }

    let trips = InlineGraph(edges: [
        Train(source: "A", destination: "C", minutes: 45),
        Train(source: "A", destination: "B", minutes: 10),
        Train(source: "B", destination: "C", minutes: 15),
    ])

    let fewest = trips.shortestPath(from: "A", to: "C")
    let fastest = trips.shortestPath(from: "A", to: "C", weight: .nonnegativeEdge(\.minutes))
    if let fewest, let fastest {
        print(fewest.vertices)  // ["A", "C"]
        print(fastest.vertices)  // ["A", "B", "C"]
    }
    // snippet.hide
    precondition(fewest?.vertices == ["A", "C"])
    precondition(fastest?.vertices == ["A", "B", "C"])
#endif
