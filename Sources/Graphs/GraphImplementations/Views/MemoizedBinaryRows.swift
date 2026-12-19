// These views list exactly the occupied positions, left before right.
// When they support endpoint lookup, it follows that same order. A custom
// binary graph can enumerate in either order or use an independent index.
protocol LeftFirstBinaryRows: BinaryIncidenceGraph where VertexDescriptor: Hashable {}
extension LazyBinaryTree: LeftFirstBinaryRows where Vertex: Hashable {}
extension MirroredBinaryForest: LeftFirstBinaryRows where VertexDescriptor: Hashable {}
extension ComputedVertexPropertyGraph: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension ComputedEdgePropertyGraph: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension CancellableGraphView: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension MemoizedGraph: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension IncomingEdgeIndex: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension DAGView: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}
extension BipartiteGraphView: LeftFirstBinaryRows where Base: LeftFirstBinaryRows {}

@usableFromInline
typealias BinaryRowReader<G: IncidenceGraph> = (MemoizedGraph<G>, G.VertexDescriptor) -> [G.EdgeDescriptor]
where G.VertexDescriptor: Hashable

private func readBinaryRow<G: LeftFirstBinaryRows>(_ graph: MemoizedGraph<G>, _ vertex: G.VertexDescriptor) -> [G.EdgeDescriptor] {
    let pair = graph.binaryEdges(of: vertex)
    return [pair.left, pair.right].compactMap { $0 }
}

// Open the conformance once per cache, without casting each vertex or edge.
@usableFromInline
func binaryRowReader<G: IncidenceGraph>(for type: G.Type) -> BinaryRowReader<G>? where G.VertexDescriptor: Hashable {
    func open<B: LeftFirstBinaryRows>(_ source: B.Type) -> BinaryRowReader<G>? {
        let read: BinaryRowReader<B> = readBinaryRow
        return (read as Any) as? BinaryRowReader<G>
    }
    guard let source = type as? any LeftFirstBinaryRows.Type else { return nil }
    return open(source)
}
