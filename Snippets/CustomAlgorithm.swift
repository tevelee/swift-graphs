import Graphs

/// Dijkstra's algorithm without a queue. It scans for the next vertex, which suits small graphs with many edges.
struct ScanningDijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>: ShortestPathAlgorithm
where Graph.VertexDescriptor: Hashable, EdgeWeight.Distance: FixedWidthInteger {
    typealias Vertex = Graph.VertexDescriptor

    enum Event {
        case vertexExamined(Vertex)
    }

    let weight: CostDefinition<Graph, EdgeWeight>

    func shortestPath(
        from source: Vertex,
        to destination: Vertex,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Vertex, Graph.EdgeDescriptor>? {
        var open = [source: EdgeWeight.Distance.zero]
        var finished: Set<Vertex> = []
        var arrivals: [Vertex: (edge: Graph.EdgeDescriptor, previous: Vertex)] = [:]

        while let (vertex, distance) = open.min(by: { $0.value < $1.value }) {
            open[vertex] = nil
            finished.insert(vertex)
            observation?.receive(.vertexExamined(vertex))
            if vertex == destination { break }

            for edge in graph.outgoingEdges(of: vertex) {
                guard let next = graph.destination(of: edge), !finished.contains(next) else { continue }
                let cost = weight.costToExplore(edge, graph).distance
                let (total, overflow) = distance.addingReportingOverflow(cost)
                // No later edge can bring a nonnegative sum back into range.
                if overflow { continue }
                if let known = open[next], known <= total { continue }
                open[next] = total
                arrivals[next] = (edge, vertex)
            }
        }

        guard finished.contains(destination) else { return nil }
        var vertices = [destination]
        var edges: [Graph.EdgeDescriptor] = []
        while let arrival = arrivals[vertices.last!] {
            vertices.append(arrival.previous)
            edges.append(arrival.edge)
        }
        return GraphPath(source: source, destination: destination, vertices: vertices.reversed(), edges: edges.reversed())
    }
}

extension ShortestPathAlgorithm {
    static func scanningDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(
        weight: CostDefinition<G, W>
    ) -> Self where Self == ScanningDijkstra<G, W>, G.VertexDescriptor: Hashable, W.Distance: FixedWidthInteger {
        .init(weight: weight)
    }
}

let trains = WeightedGraph<String, UInt> {
    ("Home", "Office", 9)
    ("Home", "Market", 4)
    ("Market", "Office", 3)
}
let route = trains.shortestPath(from: "Home", to: "Office", using: .scanningDijkstra(weight: .value))
if let route { print(route.vertices) }  // ["Home", "Market", "Office"]

// Observers attach the same way as with the built-in strategies.
let sameRoute = trains.shortestPath(
    from: "Home",
    to: "Office",
    using: .scanningDijkstra(weight: .value).observing { event in
        if case .vertexExamined(let stop) = event { print(stop) }
    }
)
// snippet.hide
precondition(route?.vertices == ["Home", "Market", "Office"] && route?.edges.count == 2)
precondition(route == sameRoute)
precondition(trains.shortestPath(from: "Office", to: "Home", using: .scanningDijkstra(weight: .value)) == nil)
precondition(trains.shortestPath(from: "Home", to: "Home", using: .scanningDijkstra(weight: .value))?.vertices == ["Home"])

// The first route exceeds UInt8.max. The second fits exactly.
let fares = WeightedGraph<Int, UInt8>(edges: [(0, 1, 200), (1, 3, 60), (0, 2, 250), (2, 3, 5), (1, 4, 70)])
precondition(fares.shortestPath(from: 0, to: 3, using: .scanningDijkstra(weight: .value))?.vertices == [0, 2, 3])
precondition(fares.shortestPath(from: 0, to: 4, using: .scanningDijkstra(weight: .value)) == nil)
