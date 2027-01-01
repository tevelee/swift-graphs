/// These graphs can count vertices and edges without consuming either listing.
/// In particular, a graph family can answer the density bound without building
/// a potentially large projection. A client's counts may enumerate the graph.
@usableFromInline
protocol IndependentListCounts {}

extension InlineGraph: IndependentListCounts {}
extension KeyedGraph: IndependentListCounts {}
extension AdjacencyMatrix: IndependentListCounts {}
extension StorageBackedAdjacencyList: IndependentListCounts
where VertexStore == OrderedVertexStorage, EdgeStore == IndexedOrderedEdgeStorage<OrderedVertexStorage.Vertex> {}

extension ReversedGraphView: IndependentListCounts where Base: IndependentListCounts {}
extension UndirectedGraphView: IndependentListCounts where Base: IndependentListCounts {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph: IndependentListCounts {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension PathGraph: IndependentListCounts {}
    extension CycleGraph: IndependentListCounts {}
    extension StarGraph: IndependentListCounts {}
    extension WheelGraph: IndependentListCounts {}
    extension LadderGraph: IndependentListCounts {}
    extension HypercubeGraph: IndependentListCounts {}
    extension PetersenGraph: IndependentListCounts {}
    extension CompleteGraph: IndependentListCounts {}
    extension CompleteBipartiteGraph: IndependentListCounts {}
#endif

extension VertexListGraph where VertexDescriptor: Hashable {
    /// A caller's vertexCount may consume the only listing. Keep it when counting
    /// so the next phase can reuse the same order without asking for it again.
    @inlinable
    func countedVertices() -> (vertices: UniqueElements<VertexDescriptor>?, count: Int) {
        if Self.self is any IndependentListCounts.Type { return (nil, vertexCount) }
        let listing = vertexIndex().descriptors
        return (listing, listing.count)
    }
}
