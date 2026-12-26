import Graphs
import VerificationEngine
import VerificationModel

extension FamilyQuery {
    static var worker: WorkerOperation {
        WorkerOperation(id) { (query: Self) in try query.observe() }
    }

    func observe() throws -> FamilyObservation {
        switch family {
            case .path: return observe(PathGraph(vertexCount: size))
            case .cycle: return observe(CycleGraph(vertexCount: size))
            case .star: return observe(StarGraph(leafCount: size))
            case .wheel: return observe(WheelGraph(spokeCount: size))
            case .ladder: return observe(LadderGraph(rungCount: size))
            case .complete: return observe(CompleteGraph(vertexCount: size))
            case .completeBipartite:
                guard let right else { throw ProbeError.invalidInput }
                return observe(CompleteBipartiteGraph(leftCount: size, rightCount: right))
            case .hypercube: return observe(HypercubeGraph(dimension: size))
            case .petersen: return observe(PetersenGraph())
        }
    }

    private func observe<G: VertexListGraph & EdgeListGraph & BidirectionalGraph & EdgeLookupGraph & AdjacencyGraph>(
        _ graph: G
    ) -> FamilyObservation where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
        let vertices = Array(graph.vertices())
        let targets = vertices + [-1, graph.vertexCount]
        return FamilyObservation(
            vertices: vertices,
            edges: graph.edges().map { Link($0.source, $0.destination) },
            incoming: graph.incomingEdges(of: vertex).map(\.source),
            outgoing: graph.outgoingEdges(of: vertex).map(\.destination),
            adjacent: Array(graph.adjacentVertices(of: vertex)),
            lookup: targets.filter { graph.edge(from: vertex, to: $0) != nil },
            inDegree: graph.inDegree(of: vertex),
            outDegree: graph.outDegree(of: vertex),
            hops: vertices.contains(vertex) ? graph.unweightedDistances(from: vertex) : nil
        )
    }
}
