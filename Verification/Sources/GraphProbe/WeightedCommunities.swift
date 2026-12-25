import Graphs
import VerificationModel

/// The graph listing differs from the visit order. Each listing and row can be consumed only once.
private final class CommunityInput: BidirectionalGraph, VertexListGraph, EdgeListGraph {
    let fixture: Fixture
    var listings = 0
    var incoming: [Int]
    var outgoing: [Int]

    init(_ fixture: Fixture) {
        self.fixture = fixture
        incoming = Array(repeating: 0, count: fixture.input.count)
        outgoing = incoming
    }

    func vertices() -> [Vertex] {
        listings += 1
        let ranks = fixture.input.order
        return listings == 1 ? ranks.indices.sorted { ranks[$0] < ranks[$1] }.map { fixture.vertices[$0] } : []
    }

    func edges() -> [Edge] { fixture.edges }

    func outgoingEdges(of vertex: Vertex) -> [Edge] {
        let id = fixture.vertex(vertex)
        outgoing[id] += 1
        return outgoing[id] == 1 ? Array(fixture.graph.outgoingEdges(of: vertex)) : []
    }

    func incomingEdges(of vertex: Vertex) -> [Edge] {
        let id = fixture.vertex(vertex)
        incoming[id] += 1
        return incoming[id] == 1 ? Array(fixture.graph.incomingEdges(of: vertex)) : []
    }

    func source(of edge: Edge) -> Vertex? { fixture.graph.source(of: edge) }
    func destination(of edge: Edge) -> Vertex? { fixture.graph.destination(of: edge) }
}

extension Fixture {
    func weightedCommunities(_ strategy: String) throws -> WeightedCommunities {
        guard input.hasValidCommunityStrengths else { throw ProbeError.invalidInput }
        let client = CommunityInput(self)
        let order: SortedVertexOrdering<CommunityInput>
        switch strategy {
            case "sorted": order = .sorted { vertex($0) < vertex($1) }
            case "largestDegreeFirst": order = .largestDegreeFirst()
            default: throw ProbeError.unknownOperation(strategy)
        }
        var visits: [Int] = []
        var strengths: [Int] = []
        var events: [WeightedCommunities.Event] = []
        let algorithm = LouvainCommunityDetection<CommunityInput>(resolution: Double(input.parameter) / 2)
            .ordered(using: order.observing { visits.append(vertex($0)) })
            .weighted(
                by: .edge { descriptor in
                    let id = edge(descriptor)
                    strengths.append(id)
                    return Double(input.edges[id].weight)
                }
            )
        let result = client.detectCommunities(
            using: algorithm.observing { event in
                switch event {
                    case .phaseStarted(let phase): events.append(.start(phase))
                    case .vertexMoved(let member, let community): events.append(.move(vertex: vertex(member), community: community))
                    case .iterationCompleted(let phase, let score): events.append(.finish(phase: phase, modularity: score))
                    case .modularityImproved(let score): events.append(.improvement(score))
                    @unknown default: break
                }
            }
        )
        return WeightedCommunities(
            groups: result.communities.map { $0.map(vertex) },
            modularity: result.modularity,
            visits: visits,
            strengths: strengths,
            events: events,
            reads: [client.listings] + client.incoming + client.outgoing
        )
    }
}
