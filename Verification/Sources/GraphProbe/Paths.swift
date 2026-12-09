import Graphs
import VerificationModel

extension Fixture {
    func pathResult(_ family: String, _ strategy: String) throws -> any Encodable {
        guard let s = input.source, let t = input.target else { throw ProbeError.invalidInput }
        let source = vertices[s]
        let target = vertices[t]
        switch (family, strategy) {
            case ("path", "dijkstra"):
                return graph.shortestPath(from: source, to: target, using: .dijkstra(weight: weight)).map(route)
            case ("path", "bidirectional"):
                return graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: weight)).map(route)
            case ("path", "astar"):
                return graph.shortestPath(from: source, to: target, using: .aStar(weight: weight, heuristic: .uniform(0))).map(route)
            case ("path", "hierarchy"):
                let ch = graph.contractionHierarchy(weight: weight, vertexRank: { input.order[vertex($0)] })
                return vertices.map { a in
                    vertices.map { b in
                        DistanceAndPath(distance: ch.shortestDistance(from: a, to: b), path: ch.shortestPath(from: a, to: b).map(route))
                    }
                }
            case ("path", "until"):
                return graph.shortestPath(from: source, until: { $0 == target }, using: .dijkstra(weight: weight)).map(route)
            case ("distance", "negativeCycleSPFA"):
                return graph.shortestPaths(from: source, using: .spfa(weight: weight)).hasNegativeCycle
            case ("distance", "negativeCycleBellmanFord"):
                return graph.shortestPaths(from: source, using: .bellmanFord(weight: weight)).hasNegativeCycle
            case ("distance", "reversed"):
                let view = graph.reversed()
                let result = view.shortestDistances(from: source, using: .dijkstra(weight: view.costFromBase(weight)))
                return vertices.map { result[$0] }
            case ("distance", "undirected"):
                let view = graph.undirected()
                let result = view.shortestDistances(from: source, using: .dijkstra(weight: view.costFromBase(weight)))
                return vertices.map { result[$0] }
            case ("distance", "weighted"):
                let result = graph.shortestDistances(from: source, using: .dijkstra(weight: weight))
                return vertices.map { result[$0] }
            case ("distance", "csr"):
                return try storedDistances(in: StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges()), from: s)
            case ("distance", "coo"):
                return try storedDistances(in: StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges()), from: s)
            case ("distance", "matrix"):
                return try storedDistances(in: AdjacencyMatrix(), from: s)
            case ("distance", "dial"):
                let result = graph.shortestDistances(from: source, maximumEdgeWeight: input.edges.map(\.weight).max() ?? 0) { input.edges[edge($0)].weight }
                return vertices.map { result[$0] }
            case ("distance", "hops"):
                let result = graph.unweightedDistances(from: source)
                return vertices.map { result[$0] }
            case ("distance", "spfa"), ("distance", "bellmanFord"):
                let result =
                    strategy == "spfa"
                    ? graph.shortestPaths(from: source, using: .spfa(weight: weight))
                    : graph.shortestPaths(from: source, using: .bellmanFord(weight: weight))
                return vertices.map { descriptor -> DistanceAndPath in
                    let cost: Double? = if case .finite(let d) = result.distance(to: descriptor) { d } else { nil }
                    return DistanceAndPath(distance: cost, path: result.path(from: source, to: descriptor, in: graph).map(route))
                }
            case ("distance", "floydWarshall"), ("distance", "johnson"):
                let result =
                    strategy == "johnson"
                    ? graph.shortestPathsForAllPairs(using: .johnson(edgeWeight: weight))
                    : graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
                return vertices.map { a in
                    vertices.map { b -> DistanceAndPath in
                        let cost: Double? = if case .finite(let d) = result.distance(from: a, to: b) { d } else { nil }
                        return DistanceAndPath(distance: cost, path: result.path(from: a, to: b, in: graph).map(route))
                    }
                }
            case ("paths", "all"):
                return graph.allPaths(from: source, to: target).map(route)
            case ("paths", "shortest"):
                return graph.allShortestPaths(from: source, to: target, weight: weight).map(route)
            case ("paths", "yen"):
                return graph.kShortestPaths(from: source, to: target, k: input.parameter, using: .yen(weight: weight)).map(route)
            case ("search", "bfs"):
                return graph.search(from: source, using: .bfs()).map { vertex($0.currentVertex) }
            case ("search", "dfs"):
                return graph.search(from: source, using: .dfs()).map { vertex($0.currentVertex) }
            case ("search", "depthLimited"):
                return graph.reachableVertices(from: source, using: .depthLimitedDFS(maxDepth: UInt(input.parameter))).map(vertex)
            case ("orbit", "firstVisit"), ("orbit", "floyd"):
                let next = { (v: Int) in input.edges.first { $0.source == v }?.target ?? v }
                let orbit = strategy == "floyd" ? Orbit(from: s, using: .floyd(), successor: next) : Orbit(from: s, using: .firstVisit(), successor: next)
                return [orbit.vertices, [orbit.cycleStart, orbit.period]]
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}

extension Fixture {
    private func storedDistances<G: IncidenceGraph & MutableGraph>(in empty: G, from source: Int) throws -> [Double?]
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        var backend = empty
        let labels = (0 ..< input.count).map { _ in backend.addVertex() }
        var weights: [G.EdgeDescriptor: Double] = [:]
        for arc in input.edges {
            guard let edge = backend.addEdge(from: labels[arc.source], to: labels[arc.target]) else { throw ProbeError.invalidInput }
            weights[edge] = Double(arc.weight)
        }
        let result = backend.shortestDistances(from: labels[source], using: .dijkstra(weight: .map(weights, default: .infinity)))
        return labels.map { result[$0] }
    }
}
