import Graphs
import VerificationEngine
import VerificationModel

/// Each graph query supplies a fresh cursor. Copies of that cursor share their position.
private struct CursorGraph: BidirectionalGraph, VertexListGraph, EdgeListGraph {
    let base: AdjacencyList
    typealias VertexDescriptor = Vertex
    typealias EdgeDescriptor = Edge
    func vertices() -> AnyIterator<Vertex> { AnyIterator(base.vertices().makeIterator()) }
    func edges() -> AnyIterator<Edge> { AnyIterator(base.edges().makeIterator()) }
    var vertexCount: Int { base.vertexCount }
    var edgeCount: Int { base.edgeCount }
    func outgoingEdges(of v: Vertex) -> AnyIterator<Edge> { AnyIterator(base.outgoingEdges(of: v).makeIterator()) }
    func incomingEdges(of v: Vertex) -> AnyIterator<Edge> { AnyIterator(base.incomingEdges(of: v).makeIterator()) }
    func inDegree(of v: Vertex) -> Int { base.inDegree(of: v) }
    func outDegree(of v: Vertex) -> Int { base.outDegree(of: v) }
    func source(of e: Edge) -> Vertex? { base.source(of: e) }
    func destination(of e: Edge) -> Vertex? { base.destination(of: e) }
}

extension GraphProduct {
    var worker: WorkerOperation {
        WorkerOperation(id) { (factors: ProductFactors) in try observe(factors) }
    }

    func observe(_ factors: ProductFactors) throws -> ProductObservation {
        guard factors.isValid else { throw ProbeError.invalidInput }
        func fixture(_ rows: [[Int]]) throws -> Fixture {
            let arcs = rows.enumerated().flatMap { source, targets in
                targets.map { Arc(source: source, target: $0, weight: 1, capacity: 1) }
            }
            return try Fixture(Input(count: rows.count, edges: arcs, order: Array(rows.indices), source: nil, target: nil, parameter: 0))
        }
        let left = try fixture(factors.left)
        let right = try fixture(factors.right)
        typealias ProductVertex = Pair<Vertex, Vertex>
        let pairs = left.vertices.flatMap { a in right.vertices.map { ProductVertex(a, $0) } }
        let labels = Dictionary(uniqueKeysWithValues: zip(pairs, pairs.indices))
        func snapshot<G: VertexListGraph & EdgeListGraph & BidirectionalGraph>(_ graph: G) -> ProductObservation
        where G.VertexDescriptor == ProductVertex, G.EdgeDescriptor == SimpleEdge<ProductVertex> {
            func link(_ edge: G.EdgeDescriptor) -> Link { Link(labels[edge.source] ?? -1, labels[edge.destination] ?? -1) }
            return ProductObservation(
                vertexCount: graph.vertexCount,
                edgeCount: graph.edgeCount,
                vertices: graph.vertices().map { labels[$0] ?? -1 },
                edges: graph.edges().map(link),
                rows: pairs.map { vertex in
                    let hops = graph.unweightedDistances(from: vertex)
                    return ProductObservation.Row(
                        outgoing: graph.outgoingEdges(of: vertex).map(link),
                        incoming: graph.incomingEdges(of: vertex).map(link),
                        outDegree: graph.outDegree(of: vertex),
                        inDegree: graph.inDegree(of: vertex),
                        hops: pairs.map { hops[$0] }
                    )
                }
            )
        }
        func product<R: BidirectionalGraph & EdgeListGraph & VertexListGraph>(with rhs: R) -> ProductObservation where R.VertexDescriptor == Vertex {
            switch self {
                case .cartesian: return snapshot(left.graph.cartesianProduct(with: rhs))
                case .tensor: return snapshot(left.graph.tensorProduct(with: rhs))
                case .strong: return snapshot(left.graph.strongProduct(with: rhs))
                case .lexicographic: return snapshot(left.graph.lexicographicProduct(with: rhs))
            }
        }
        switch factors.rightAccess {
            case .stored: return product(with: right.graph)
            case .singlePass: return product(with: CursorGraph(base: right.graph))
        }
    }
}
