import Graphs
import VerificationModel

extension Fixture {
    func pathResult(_ family: String, _ strategy: String) throws -> any Encodable {
        guard let s = input.source, let t = input.target else { throw ProbeError.invalidInput }
        let source = vertices[s]
        let target = vertices[t]
        switch (family, strategy) {
            case ("path", "gridAStar"), ("path", "gridDijkstra"):
                return try gridPath(from: s, to: t, usingAStar: strategy == "gridAStar")
            case ("path", "savedBellmanFord"), ("path", "savedSPFA"):
                let saved =
                    strategy == "savedSPFA"
                    ? graph.shortestPaths(from: source, using: .spfa(weight: weight))
                    : graph.shortestPaths(from: source, using: .bellmanFord(weight: weight))
                // Query the unbound row with every start to check that it rejects other sources.
                return vertices.map { saved.unbound.path(from: $0, to: target, in: graph).map(route) }
            case ("path", "dijkstra"):
                return graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(weight))).map(route)
            case ("path", "bidirectional"):
                return graph.shortestPath(from: source, to: target, using: .bidirectionalDijkstra(weight: .nonnegative(weight))).map(route)
            case ("path", "astar"):
                return graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(weight), heuristic: .uniform(0))).map(route)
            case ("path", "astarConsistent"), ("path", "astarAdmissible"):
                return graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(weight), heuristic: try estimate())).map(route)
            case ("path", "dijkstraUntilAny"), ("path", "astarUntilAny"):
                guard let goalIDs = input.goals else { throw ProbeError.invalidInput }
                let goals = Set(goalIDs.map { vertices[$0] })
                if strategy == "dijkstraUntilAny" {
                    return graph.shortestPath(from: source, until: goals.contains, using: .dijkstra(weight: .nonnegative(weight))).map(route)
                }
                return graph.shortestPath(
                    from: source,
                    until: goals.contains,
                    using: .aStar(weight: .nonnegative(weight), heuristic: try estimate())
                ).map(route)
            case ("path", "hierarchy"):
                let ch = graph.contractionHierarchy(weight: .nonnegative(weight), vertexRank: { input.order[vertex($0)] })
                return vertices.map { a in
                    vertices.map { b in
                        DistanceAndPath(distance: ch.shortestDistance(from: a, to: b), path: ch.shortestPath(from: a, to: b).map(route))
                    }
                }
            case ("path", "until"):
                return graph.shortestPath(from: source, until: { $0 == target }, using: .dijkstra(weight: .nonnegative(weight))).map(route)
            case ("distance", "negativeCycleSPFA"):
                return graph.shortestPaths(from: source, using: .spfa(weight: weight)).hasNegativeCycle
            case ("distance", "negativeCycleBellmanFord"):
                return graph.shortestPaths(from: source, using: .bellmanFord(weight: weight)).hasNegativeCycle
            case ("distance", "reversed"):
                let view = graph.reversed()
                let result = view.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(view.costFromBase(weight))))
                return vertices.map { result[$0] }
            case ("distance", "undirected"):
                let view = graph.undirected()
                let result = view.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(view.costFromBase(weight))))
                return vertices.map { result[$0] }
            case ("distance", "weighted"):
                let result = graph.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(weight)))
                return vertices.map { result[$0] }
            case ("distance", "csr"):
                return try storedDistances(in: StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().indexed()), from: s)
            case ("distance", "coo"):
                return try storedDistances(in: StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().indexed()), from: s)
            case ("distance", "matrix"):
                return try storedDistances(in: AdjacencyMatrix(), from: s)
            case ("distance", "dial"):
                let bound = input.edges.map(\.weight).max() ?? 0
                let result = graph.shortestDistances(from: source, using: .dial(maximumEdgeWeight: bound, weight: .edge { self.input.edges[self.edge($0)].weight }))
                return vertices.map { result[$0] }
            case ("distance", "hops"):
                let result = graph.shortestDistances(from: source)
                return vertices.map { result[$0] }
            case ("distance", "spfa"), ("distance", "bellmanFord"):
                let result =
                    strategy == "spfa"
                    ? graph.shortestPaths(from: source, using: .spfa(weight: weight))
                    : graph.shortestPaths(from: source, using: .bellmanFord(weight: weight))
                return vertices.map { descriptor -> DistanceAndPath in
                    let cost: Double? = if case .finite(let d) = result.distance(to: descriptor) { d } else { nil }
                    return DistanceAndPath(distance: cost, path: result.path(to: descriptor).map(route))
                }
            case ("distance", "floydWarshall"), ("distance", "johnson"):
                let result =
                    strategy == "johnson"
                    ? graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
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
                return graph.allShortestPaths(from: source, to: target, weight: .nonnegative(weight)).map(route)
            case ("paths", "yen"):
                return graph.kShortestPaths(from: source, to: target, k: input.parameter, using: .yen(weight: .nonnegative(weight))).map(route)
            case ("orbit", "firstVisit"), ("orbit", "floyd"):
                let next = { (v: Int) in input.edges.first { $0.source == v }?.target ?? v }
                let orbit = strategy == "floyd" ? Orbit(from: s, using: .floyd(), successor: next) : Orbit(from: s, using: .firstVisit(), successor: next)
                return [orbit.vertices, [orbit.cycleStart, orbit.period]]
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}

extension Fixture {
    private func gridPath(from source: Int, to target: Int, usingAStar: Bool) throws -> Route? {
        guard let layout = input.grid, layout.width > 0, layout.cells.count == input.count, let last = layout.cells.max() else {
            throw ProbeError.invalidInput
        }
        let grid = GridGraph(width: layout.width, height: last / layout.width + 1)
        let cells = layout.cells.map { GridGraph.Vertex(x: $0 % layout.width, y: $0 / layout.width) }
        let ids = Dictionary(uniqueKeysWithValues: zip(cells, cells.indices))
        let passages = Dictionary(
            uniqueKeysWithValues: input.edges.enumerated().map { id, e in
                (GridGraph.Edge(source: cells[e.source], destination: cells[e.target]), id)
            }
        )
        let map = grid.filtered(includeVertex: { ids[$0] != nil }, includeEdge: { passages[$0] != nil })
        let weight = CostDefinition<FilteredGraphView<GridGraph>, Double> { e, _ in Double(input.edges[passages[e]!].weight) }
        let goal = cells[target]
        let path: GraphPath<GridGraph.Vertex, GridGraph.Edge>?
        if usingAStar {
            path = map.shortestPath(
                from: cells[source],
                to: goal,
                using: .aStar(
                    weight: .nonnegative(weight),
                    heuristic: .init { cell, _ in
                        Double(abs(cell.x - goal.x) + abs(cell.y - goal.y))
                    }
                )
            )
        } else {
            path = map.shortestPath(from: cells[source], to: goal, using: .dijkstra(weight: .nonnegative(weight)))
        }
        return path.map {
            Route(
                source: ids[$0.source] ?? -1,
                destination: ids[$0.destination] ?? -1,
                vertices: $0.vertices.map { ids[$0] ?? -1 },
                edges: $0.edges.map { passages[$0] ?? -1 }
            )
        }
    }

    private func storedDistances<G: IncidenceGraph & MutableGraph>(in empty: G, from source: Int) throws -> [Double?]
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        let (backend, labels, weight) = try weightedStorage(empty, count: input.count, arcs: input.edges)
        let result = backend.shortestDistances(from: labels[source], using: .dijkstra(weight: .nonnegative(weight)))
        return labels.map { result[$0] }
    }
}
