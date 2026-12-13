import Graphs
import VerificationModel

extension Fixture {
    func estimate() throws -> Heuristic<AdjacencyList, Double> {
        guard let estimates = input.heuristic else { throw ProbeError.invalidInput }
        return .init { v, _ in Double(estimates[vertex(v)]) }
    }

    /// Keep original descriptors in the wire result, including parallel and non-tree edges.
    func searchResult(_ family: String, _ strategy: String) throws -> any Encodable {
        if strategy == "multiSourceHops" || strategy == "multiSourceDepthLimited" {
            guard let ids = input.sources else { throw ProbeError.invalidInput }
            let starts = ids.map { vertices[$0] }
            if family == "distance" {
                let costs = graph.unweightedDistances(fromAnyOf: starts)
                return vertices.map { costs[$0] }
            }
            return graph.reachableVertices(fromAnyOf: starts, using: .dfs().withinDepth(UInt(input.parameter), revisiting: .whenShallower)).map(vertex).sorted()
        }
        guard let s = input.source else { throw ProbeError.invalidInput }
        let source = vertices[s]
        func visit(_ start: Vertex, _ v: Vertex, _ value: Double, _ path: [Vertex], _ arcs: [Edge]) -> DistanceAndPath {
            DistanceAndPath(distance: value, path: Route(source: vertex(start), destination: vertex(v), vertices: path.map(vertex), edges: arcs.map(edge)))
        }
        func trace(_ result: TraversalResult<Vertex, Edge>) -> TraversalTrace {
            TraversalTrace(vertices: result.vertices.map(vertex), edges: result.edges.map(edge))
        }
        switch (family, strategy) {
            case ("search", "bfs"):
                return graph.search(from: source, using: .bfs()).map { vertex($0.currentVertex) }
            case ("search", "dfs"):
                return graph.search(from: source, using: .dfs()).map { vertex($0.currentVertex) }
            case ("search", "depthLimited"):
                return graph.reachableVertices(from: source, using: .dfs().withinDepth(UInt(input.parameter), revisiting: .whenShallower)).map(vertex).sorted()
            case ("search", "dfsPreorder"):
                return graph.search(from: source, using: .dfs(order: .preorder)).map(vertex)
            case ("search", "dfsPostorder"):
                return graph.search(from: source, using: .dfs(order: .postorder)).map(vertex)
            case ("search", "bfsFiltered"):
                return graph.search(from: source, using: .bfs().allowingTraversal { input.edges[edge($0.via)].weight <= input.parameter }).map {
                    visit(source, $0.currentVertex, Double($0.depth()), $0.vertices(in: graph), $0.edges(in: graph))
                }
            case ("search", "dfsFiltered"), ("search", "iterativelyDeepening"):
                func snapshot(_ row: DepthFirstSearch<AdjacencyList>.Result) -> DistanceAndPath {
                    let v = row.currentVertex
                    return visit(source, v, Double(row.depth()), row.vertices(to: v, in: graph), row.edges(to: v, in: graph))
                }
                if strategy == "dfsFiltered" {
                    return graph.search(from: source, using: .dfs().allowingTraversal { input.edges[edge($0.via)].weight <= input.parameter }).map(snapshot)
                }
                return graph.search(from: source, using: .iterativelyDeepeningDFS(maxDepth: UInt(input.parameter))).map(snapshot)
            case ("search", "dijkstra"):
                return Array(graph.search(from: source, using: .dijkstra(edgeWeight: .nonnegative(weight)))).map {
                    visit($0.source, $0.currentVertex, $0.currentDistance(), $0.vertices(in: graph), $0.edges(in: graph))
                }
            case ("search", "uniformCost"):
                return Array(graph.search(from: source, using: .uniformCostSearch(edgeWeight: .nonnegative(weight)))).map {
                    visit($0.source, $0.currentVertex, $0.currentDistance(), $0.vertices(in: graph), $0.edges(in: graph))
                }
            case ("search", "astar"):
                return Array(graph.search(from: source, using: .aStar(edgeWeight: .nonnegative(weight), heuristic: try estimate()))).map {
                    visit($0.source, $0.currentVertex, $0.currentDistance(), $0.vertices(in: graph), $0.edges(in: graph))
                }
            case ("distance", "bfsFiltered"):
                guard let t = input.target else { throw ProbeError.invalidInput }
                return graph.unweightedDistance(
                    from: source,
                    to: vertices[t],
                    using: .bfs().allowingTraversal { _, to in input.order[vertex(to)] <= input.parameter }
                )
            case ("traversal", "bfs"): return trace(graph.traverse(from: source, using: .bfs()))
            case ("traversal", "dfsPreorder"): return trace(graph.traverse(from: source, using: .dfs(order: .preorder)))
            case ("traversal", "dfsPostorder"): return trace(graph.traverse(from: source, using: .dfs(order: .postorder)))
            case ("traversal", "bestFirst"):
                return trace(graph.traverse(from: source, using: .bestFirst(heuristic: .init { v, _ in input.order[vertex(v)] })))
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}
