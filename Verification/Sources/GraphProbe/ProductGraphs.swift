import Graphs
import VerificationEngine
import VerificationModel

/// A factor vertex can occur in many product vertices. Restrict reads only
/// within one product row, never across independent rows or searches.
final class ProductRowReads {
    private var recording = false
    private var seen: [String: Set<Vertex>] = [:]
    private var duplicates: [String] = []

    func inspect<T>(_ query: () -> T) -> (T, [String]) {
        recording = true
        defer {
            recording = false
            seen.removeAll()
            duplicates.removeAll()
        }
        let result = query()
        return (result, duplicates)
    }

    func open(_ name: String, at vertex: Vertex) -> Bool {
        guard recording else { return true }
        if seen[name, default: []].insert(vertex).inserted { return true }
        duplicates.append(name)
        return false
    }
}

struct ProductCursorGraph: BidirectionalGraph, VertexListGraph, EdgeListGraph {
    let base: AdjacencyList
    let side: String
    let reads: ProductRowReads
    typealias VertexDescriptor = Vertex
    typealias EdgeDescriptor = Edge
    func vertices() -> AnyIterator<Vertex> { AnyIterator(base.vertices().makeIterator()) }
    func edges() -> AnyIterator<Edge> { AnyIterator(base.edges().makeIterator()) }
    var vertexCount: Int { base.vertexCount }
    var edgeCount: Int { base.edgeCount }
    func outgoingEdges(of v: Vertex) -> AnyIterator<Edge> {
        guard reads.open(side + " outgoing", at: v) else { return AnyIterator { nil } }
        return AnyIterator(base.outgoingEdges(of: v).makeIterator())
    }
    func incomingEdges(of v: Vertex) -> AnyIterator<Edge> {
        guard reads.open(side + " incoming", at: v) else { return AnyIterator { nil } }
        return AnyIterator(base.incomingEdges(of: v).makeIterator())
    }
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
        let reads = ProductRowReads()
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
                    let (outgoing, outRereads) = reads.inspect { graph.outgoingEdges(of: vertex).map(link) }
                    let (incoming, inRereads) = reads.inspect { graph.incomingEdges(of: vertex).map(link) }
                    return ProductObservation.Row(
                        outgoing: outgoing,
                        incoming: incoming,
                        outDegree: graph.outDegree(of: vertex),
                        inDegree: graph.inDegree(of: vertex),
                        hops: pairs.map { hops[$0] },
                        rereads: outRereads + inRereads
                    )
                }
            )
        }
        func product<L: BidirectionalGraph & EdgeListGraph & VertexListGraph, R: BidirectionalGraph & EdgeListGraph & VertexListGraph>(
            _ lhs: L,
            _ rhs: R
        ) -> ProductObservation where L.VertexDescriptor == Vertex, R.VertexDescriptor == Vertex {
            let products = lhs.products(with: rhs)
            switch self {
                case .cartesian: return snapshot(products.cartesian())
                case .tensor: return snapshot(products.tensor())
                case .strong: return snapshot(products.strong())
                case .lexicographic: return snapshot(products.lexicographic())
            }
        }
        let leftCursor = ProductCursorGraph(base: left.graph, side: "left", reads: reads)
        let rightCursor = ProductCursorGraph(base: right.graph, side: "right", reads: reads)
        switch (factors.leftAccess, factors.rightAccess) {
            case (.stored, .stored): return product(left.graph, right.graph)
            case (.singlePass, .stored): return product(leftCursor, right.graph)
            case (.stored, .singlePass): return product(left.graph, rightCursor)
            case (.singlePass, .singlePass): return product(leftCursor, rightCursor)
        }
    }
}
