import Graphs
import Testing
import VerificationModel

@testable import GraphVerification

/// Cross storage with the choices callers make after constructing the graph. The matrix
/// stores one edge per ordered pair, so only the other three backends get parallel edges.
@Test func clientConfigurationsMatchBoundedWalks() throws {
    var checked = 0
    for parallel in [false, true] {
        for reverseOrder in [false, true] {
            for defaulted in [false, true] {
                let fixture = ClientFixture(parallel: parallel, reverseOrder: reverseOrder, defaulted: defaulted)
                checked += try fixture.check(AdjacencyList())
                checked += try fixture.check(StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges()))
                checked += try fixture.check(StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges()))
                if !parallel { checked += try fixture.check(AdjacencyMatrix()) }
            }
        }
    }
    #expect(checked == 84)
}

private struct ClientFixture {
    let parallel: Bool
    let reverseOrder: Bool
    let defaulted: Bool

    func check<G: MutableGraph & BidirectionalGraph>(_ empty: G) throws -> Int
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        var graph = empty
        // The last vertex is isolated. The reciprocal edge has its own cost.
        let vertices = (0 ..< 5).map { _ in graph.addVertex() }
        var entries = [(0, 1, 8), (1, 0, 3), (0, 2, 1), (2, 1, 2), (1, 3, 5), (2, 2, 0)]
        if parallel { entries.append((0, 1, 0)) }
        if reverseOrder { entries.reverse() }

        var costs: [G.EdgeDescriptor: Double] = [:]
        var arcs: [Arc] = []
        for (u, v, weight) in entries {
            let inserted = graph.addEdge(from: vertices[u], to: vertices[v])
            let edge = try #require(inserted)
            let omitted = defaulted && u == 1
            if !omitted { costs[edge] = Double(weight) }
            arcs.append(Arc(source: u, target: v, weight: omitted ? 7 : weight, capacity: 0))
        }
        let cost = CostDefinition<G, Double>.map(costs, default: 7)
        let reverse = arcs.map { Arc(source: $0.target, target: $0.source, weight: $0.weight, capacity: 0) }
        let input = Input(count: vertices.count, edges: arcs, order: Array(vertices.indices), source: nil, target: nil, parameter: 0)

        var checked = 0
        func compare<View: IncidenceGraph>(_ view: View, _ weight: CostDefinition<View, Double>, _ edges: [Arc])
        where View.VertexDescriptor == G.VertexDescriptor {
            checked += 1
            for (id, source) in vertices.enumerated() {
                let expected = input.distances(from: id, arcs: edges).cost
                let distances = view.shortestDistances(from: source, using: .dijkstra(weight: .nonnegative(weight)))
                let actual = vertices.map { distances[$0] }
                #expect(actual == expected, "\(View.self) from \(id), \(self)")
            }
        }

        let reversed = graph.reversed()
        let undirected = graph.undirected()
        compare(graph, cost, arcs)
        compare(reversed, reversed.costFromBase(cost), reverse)
        compare(undirected, undirected.costFromBase(cost), arcs + reverse)
        return checked
    }
}
