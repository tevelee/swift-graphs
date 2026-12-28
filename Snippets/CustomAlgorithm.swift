import Graphs

/// Dijkstra's algorithm without a queue. It scans for the next vertex, which suits small graphs with many edges.
struct ScanningDijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>: ShortestPathUntilAlgorithm
where Graph.VertexDescriptor: Hashable, EdgeWeight.Distance: FixedWidthInteger {
    typealias Vertex = Graph.VertexDescriptor

    enum Event {
        case vertexExamined(Vertex)
    }

    let weight: CostDefinition<Graph, EdgeWeight>

    func shortestPath(
        from source: Vertex,
        until condition: @escaping (Vertex) -> Bool,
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
            if condition(vertex) {
                var vertices = [vertex]
                var edges: [Graph.EdgeDescriptor] = []
                while let current = vertices.last, let arrival = arrivals[current] {
                    vertices.append(arrival.previous)
                    edges.append(arrival.edge)
                }
                return GraphPath(source: source, destination: vertex, vertices: vertices.reversed(), edges: edges.reversed())
            }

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

        return nil
    }
}

extension ShortestPathAlgorithm {
    static func scanningDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(
        weight: CostDefinition<G, W>
    ) -> Self where Self == ScanningDijkstra<G, W>, G.VertexDescriptor: Hashable, W.Distance: FixedWidthInteger {
        .init(weight: weight)
    }
}

typealias Network = WeightedGraph<String, UInt>
let trains = Network {
    ("Home", "Office", 9)
    ("Home", "Market", 4)
    ("Market", "Office", 3)
}
let route = trains.shortestPath(from: "Home", to: "Office", using: .scanningDijkstra(weight: .value))
if let route { print(route.vertices) }  // ["Home", "Market", "Office"]

// A saved strategy also accepts a goal predicate.
let saved: ScanningDijkstra<Network, UInt> = .scanningDijkstra(weight: .value)
let nearest = trains.shortestPath(from: "Home", until: { $0 != "Home" }, using: saved)
if let nearest { print(nearest.vertices) }  // ["Home", "Market"]

// Observe a search without changing the strategy.
var examined: [String] = []
let sameRoute = trains.shortestPath(
    from: "Home",
    to: "Office",
    using: saved.observing { event in
        if case .vertexExamined(let stop) = event { examined.append(stop) }
    }
)
print(examined)  // ["Home", "Market", "Office"]
// snippet.hide
precondition(route?.vertices == ["Home", "Market", "Office"] && route?.edges.count == 2)
precondition(route == sameRoute)
precondition(examined == ["Home", "Market", "Office"])
precondition(nearest?.vertices == ["Home", "Market"])
precondition(trains.shortestPath(from: "Home", until: { _ in false }, using: .scanningDijkstra(weight: .value)) == nil)
precondition(trains.shortestPath(from: "Home", until: { _ in true }, using: saved)?.vertices == ["Home"])
precondition(trains.shortestPath(from: "Office", to: "Home", using: .scanningDijkstra(weight: .value)) == nil)
precondition(trains.shortestPath(from: "Home", to: "Home", using: .scanningDijkstra(weight: .value))?.vertices == ["Home"])

// The first route exceeds UInt8.max. The second fits exactly.
let fares = WeightedGraph<Int, UInt8>(edges: [(0, 1, 200), (1, 3, 60), (0, 2, 250), (2, 3, 5), (1, 4, 70)])
precondition(fares.shortestPath(from: 0, to: 3, using: .scanningDijkstra(weight: .value))?.vertices == [0, 2, 3])
precondition(fares.shortestPath(from: 0, to: 4, using: .scanningDijkstra(weight: .value)) == nil)
