import Graphs
import VerificationModel

private func measure<G: IncidenceGraph>(
    _ graph: G,
    from source: G.VertexDescriptor,
    to target: G.VertexDescriptor,
    weight: CostDefinition<G, Double>
) -> PathMeasures where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    let path = graph.shortestPath(from: source, to: target, using: .aStar(weight: .nonnegative(weight), heuristic: .uniform(0)))
    let valid =
        path.map { path in
            path.source == source && path.destination == target && path.vertices.first == source && path.vertices.last == target
                && path.vertices.count == path.edges.count + 1
                && path.edges.enumerated().allSatisfy { i, edge in
                    graph.source(of: edge) == path.vertices[i] && graph.destination(of: edge) == path.vertices[i + 1]
                }
        } ?? true
    return PathMeasures(
        hops: graph.unweightedDistance(from: source, to: target),
        reachesTarget: graph.search(from: source, using: .dfs()).contains { $0.currentVertex == target },
        dijkstraCost: graph.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(weight)))[target],
        aStarCost: path.map { $0.edges.reduce(0) { $0 + weight.costToExplore($1, graph) } },
        aStarRouteIsValid: valid
    )
}

extension Fixture {
    func relationResult(_ strategy: String) throws -> PathRelationResult {
        guard let relation = PathRelation(rawValue: strategy), let s = input.source, let t = input.target else { throw ProbeError.invalidInput }
        let original = measure(graph, from: vertices[s], to: vertices[t], weight: weight)
        let transformed: PathMeasures
        switch relation {
            case .transpose:
                let view = graph.reversed()
                transformed = measure(view, from: vertices[t], to: vertices[s], weight: view.costFromBase(weight))
            case .relabel:
                let labels = input.order
                let arcs = input.edges.reversed().map { Arc(source: labels[$0.source], target: labels[$0.target], weight: $0.weight, capacity: $0.capacity) }
                transformed = try measureStored(
                    in: StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges()),
                    count: input.count,
                    arcs: arcs,
                    from: labels[s],
                    to: labels[t]
                )
            case .subdivide:
                var arcs: [Arc] = []
                for (id, edge) in input.edges.enumerated() {
                    let intermediate = input.count + id
                    arcs.append(Arc(source: edge.source, target: intermediate, weight: edge.weight, capacity: edge.capacity))
                    arcs.append(Arc(source: intermediate, target: edge.target, weight: 0, capacity: edge.capacity))
                }
                transformed = try measureStored(
                    in: StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges()),
                    count: input.count + input.edges.count,
                    arcs: arcs,
                    from: s,
                    to: t
                )
            case .coalesce:
                let groups = Dictionary(grouping: input.edges) { Link($0.source, $0.target) }
                let arcs = groups.keys.sorted().compactMap { groups[$0]?.min { $0.weight < $1.weight } }
                transformed = try measureStored(in: AdjacencyMatrix(), count: input.count, arcs: arcs, from: s, to: t)
        }
        return PathRelationResult(original: original, transformed: transformed)
    }

    private func measureStored<G: MutableGraph & IncidenceGraph>(in empty: G, count: Int, arcs: [Arc], from s: Int, to t: Int) throws -> PathMeasures
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        let (graph, vertices, weight) = try weightedStorage(empty, count: count, arcs: arcs)
        return measure(graph, from: vertices[s], to: vertices[t], weight: weight)
    }
}
