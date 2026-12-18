import Graphs
import VerificationModel

extension Fixture {
    func matchingResult(_ strategy: String) throws -> Pairs {
        if strategy == "blossom" {
            let result = graph.maximumMatching(using: .blossom())
            return observe(result, labels: vertices, ids: edgeIDs, selected: result.matchingEdges, size: result.matchingSize, partner: result.partner)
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
        return observe(result, labels: labels, ids: ids, selected: result.matchingEdges, size: result.matchingSize, partner: result.partner)
    }

    private func observe<M: UndirectedIncidenceGraph & BidirectionalGraph & EdgeLookupGraph & VertexListGraph & EdgeListGraph, V: Hashable, E: Hashable>(
        _ result: M,
        labels: [V],
        ids: [E: Int],
        selected: [E],
        size: Int,
        partner: (V) -> V?
    ) -> Pairs where M.VertexDescriptor == V, M.EdgeDescriptor == MatchingEdge<V, E>, M.EdgeIdentity == Int {
        func index(_ vertex: V) -> Int { labels.firstIndex(of: vertex) ?? -1 }
        func step(_ link: MatchingEdge<V, E>) -> MatchingStep {
            MatchingStep(
                edge: ids[link.base] ?? -1,
                position: result.edgeIdentity(of: link),
                source: result.source(of: link) == link.source ? index(link.source) : -1,
                destination: result.destination(of: link) == link.destination ? index(link.destination) : -1
            )
        }
        var pairs = Pairs(size: size, partners: labels.map { partner($0).map(index) }, edges: selected.map { ids[$0] ?? -1 })
        pairs.vertices = result.vertices().map(index).sorted()
        pairs.members = result.edges().map { ids[$0.base] ?? -1 }
        pairs.outgoing = labels.map { result.outgoingEdges(of: $0).map(step) }
        pairs.incoming = labels.map { result.incomingEdges(of: $0).map(step) }
        pairs.lookup = labels.map { u in labels.map { result.edge(from: u, to: $0).map(step) } }

        // Substitute a different original edge at the same pair position.
        // Endpoints and position alone cannot distinguish the two selections.
        let links = selected.compactMap { edge -> (first: V, second: V, edge: E)? in
            guard let id = ids[edge] else { return nil }
            let arc = input.edges[id]
            return (labels[arc.source], labels[arc.target], edge)
        }
        for (edge, id) in ids where !selected.contains(edge) {
            let arc = input.edges[id]
            let u = labels[arc.source]
            let v = labels[arc.target]
            guard let position = links.firstIndex(where: { ($0.first == u && $0.second == v) || ($0.first == v && $0.second == u) }) else { continue }
            var alternatives = links
            alternatives[position].edge = edge
            let other = GeneralMatchingResult(vertices: labels, pairs: alternatives)
            let alternativesAtPair = other.outgoingEdges(of: u) + other.outgoingEdges(of: v)
            if alternativesAtPair.contains(where: { result.source(of: $0) != nil || result.destination(of: $0) != nil }) {
                pairs.acceptedAlternatives.append(id)
            }
        }
        pairs.acceptedAlternatives.sort()
        return pairs
    }
}
