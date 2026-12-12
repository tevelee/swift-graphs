import Graphs
import Testing

struct StrategyDispatchTests {
    private struct Stop { let id: Int }

    private struct FirstHop<G: IncidenceGraph>: TraversalAlgorithm where G.VertexDescriptor == Stop {
        typealias Graph = G
        typealias Event = Never

        func traverse(from source: Stop, in graph: G, observation: AlgorithmObservation<Never>?) -> TraversalResult<Stop, G.EdgeDescriptor> {
            let edges = Array(graph.outgoingEdges(of: source))
            return .init(vertices: [source] + edges.compactMap(graph.destination(of:)), edges: edges)
        }
    }

    // The test network consists of one-hop routes with equal fares.
    private struct DirectRoutes<G: IncidenceGraph>: ShortestPathAlgorithm, AllPathsAlgorithm, AllShortestPathsUntilAlgorithm, KShortestPathsAlgorithm
    where G.VertexDescriptor == Stop {
        typealias Graph = G
        typealias Event = Never
        typealias Weight = Int
        typealias Route = Path<Stop, G.EdgeDescriptor>

        func allShortestPaths(from source: Stop, until condition: @escaping (Stop) -> Bool, in graph: G, observation: AlgorithmObservation<Never>?) -> [Route] {
            graph.outgoingEdges(of: source).compactMap { edge in
                guard let stop = graph.destination(of: edge), condition(stop) else { return nil }
                return Route(source: source, destination: stop, vertices: [source, stop], edges: [edge])
            }
        }

        func allPaths(from source: Stop, to destination: Stop, in graph: G) -> [Route] {
            allShortestPaths(from: source, until: { $0.id == destination.id }, in: graph, observation: nil)
        }

        func shortestPath(from source: Stop, to destination: Stop, in graph: G, observation: AlgorithmObservation<Never>?) -> Route? {
            allPaths(from: source, to: destination, in: graph).first
        }

        func allShortestPaths(from source: Stop, to destination: Stop, in graph: G, observation: AlgorithmObservation<Never>?) -> [Route] {
            allPaths(from: source, to: destination, in: graph)
        }

        func kShortestPaths(from source: Stop, to destination: Stop, k: Int, in graph: G, observation: AlgorithmObservation<Never>?) -> [Route] {
            Array(allPaths(from: source, to: destination, in: graph).prefix(k))
        }
    }

    @Test func graphForwardsToTheClientStrategyWithItsOwnDescriptorType() {
        let start = Stop(id: 0)
        let end = Stop(id: 1)
        let stops = LazyIncidenceGraph { (stop: Stop) in stop.id == start.id ? [end, end] : [] }
        let direct = FirstHop().traverse(from: start, in: stops)
        let forwarded = stops.traverse(from: start, using: FirstHop())
        #expect(forwarded.vertices.map(\.id) == direct.vertices.map(\.id))
        #expect(forwarded.edges.count == 2)

        let paths = DirectRoutes().allPaths(from: start, to: end, in: stops)
        #expect(stops.shortestPath(from: start, to: end, using: DirectRoutes())?.vertices.map(\.id) == [0, 1])
        #expect(stops.allPaths(from: start, to: end, using: DirectRoutes()).count == paths.count)
        #expect(stops.allShortestPaths(from: start, to: end, using: DirectRoutes()).count == 2)
        #expect(stops.allShortestPaths(from: start, until: { $0.id == 1 }, using: DirectRoutes()).count == 2)
        #expect(stops.kShortestPaths(from: start, to: end, k: 1, using: DirectRoutes()).count == 1)
        #expect(stops.shortestPath(from: end, to: start, using: DirectRoutes()) == nil)
    }
}
