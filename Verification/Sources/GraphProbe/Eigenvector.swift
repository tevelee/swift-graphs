import Graphs
import VerificationModel

/// Each descriptor keeps its input edge ID, even among parallel links.
/// Reopening a row or the vertex list returns its original, possibly exhausted cursor.
private struct RankInput: BidirectionalGraph, VertexListGraph {
    let input: Input
    let listing: AnyIterator<Int>
    let incoming: [AnyIterator<Int>]
    let outgoing: [AnyIterator<Int>]

    init(_ input: Input) {
        self.input = input
        listing = AnyIterator(input.order.makeIterator())
        incoming = (0 ..< input.count).map { vertex in
            AnyIterator(input.edges.indices.filter { input.edges[$0].target == vertex }.makeIterator())
        }
        outgoing = (0 ..< input.count).map { vertex in
            AnyIterator(input.edges.indices.filter { input.edges[$0].source == vertex }.makeIterator())
        }
    }

    var vertexCount: Int { Array(listing).count }
    func vertices() -> AnyIterator<Int> { listing }
    func incomingEdges(of vertex: Int) -> AnyIterator<Int> { incoming[vertex] }
    func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { outgoing[vertex] }
    func inDegree(of vertex: Int) -> Int { Array(incoming[vertex]).count }
    func outDegree(of vertex: Int) -> Int { Array(outgoing[vertex]).count }
    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }
}

extension Fixture {
    func eigenvectorTrace(_ strategy: String) -> [[Double?]] {
        func trace<G: BidirectionalGraph & VertexListGraph>(_ graph: G) -> [[Double?]]
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            var steps: [[Double?]] = []
            var algorithm = EigenvectorCentralityAlgorithm<G>(maxIterations: 4, tolerance: 0)
            if strategy == "weighted" {
                algorithm = algorithm.weighted(by: .edge { Double(input.edges[$0].weight) })
            }
            let observed = algorithm.observing(EigenvectorCentralityAlgorithm<G>.EventCases.iterationFinished) { step in
                steps.append((0 ..< input.count).map { step.values[$0] })
            }
            let result = graph.centrality(using: observed)
            steps.append((0 ..< input.count).map { result.values[$0] })
            return steps
        }
        let graph = RankInput(input)
        return strategy == "reversed" ? trace(graph.reversed()) : trace(graph)
    }
}
