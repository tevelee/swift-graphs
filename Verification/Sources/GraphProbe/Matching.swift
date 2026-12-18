import Graphs
import VerificationModel

extension Fixture {
    func matchingResult(_ strategy: String) throws -> Pairs {
        if strategy == "blossom" {
            let result = graph.maximumMatching(using: .blossom())
            return Pairs(
                size: result.matchingSize,
                partners: vertices.map { result.partner(of: $0).map(vertex) },
                edges: result.matchingEdges.map(edge)
            )
        }

        var bipartite = BipartiteAdjacencyList()
        let labels = (0 ..< input.count).map { bipartite.addVertex(to: $0.isMultiple(of: 2) ? .left : .right) }
        var ids: [BipartiteAdjacencyList.EdgeDescriptor: Int] = [:]
        for (id, arc) in input.edges.enumerated() {
            guard let e = bipartite.addEdge(from: labels[arc.source], to: labels[arc.target]) else { throw ProbeError.invalidInput }
            ids[e] = id
        }
        let cost = CostDefinition<BipartiteAdjacencyList, Double> { edge, _ in Double(input.edges[ids[edge]!].weight) }
        let result: MatchingResult<BipartiteAdjacencyList.VertexDescriptor, BipartiteAdjacencyList.EdgeDescriptor>
        switch strategy {
            case "hopcroftKarp": result = bipartite.maximumMatching(using: .hopcroftKarp())
            case "hungarianMinimizing": result = bipartite.maximumMatching(using: .hungarian(minimizing: cost))
            case "hungarianMaximizing": result = bipartite.maximumMatching(using: .hungarian(maximizing: cost))
            default: throw ProbeError.unknownOperation(strategy)
        }
        return Pairs(
            size: result.matchingSize,
            partners: labels.map { result.partner(of: $0).map { labels.firstIndex(of: $0) ?? -1 } },
            edges: result.matchingEdges.map { ids[$0] ?? -1 }
        )
    }
}
