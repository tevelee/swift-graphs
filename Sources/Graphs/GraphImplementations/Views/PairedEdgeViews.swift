// These views keep the original descriptors and never split an incidence pair.
// A general edge predicate can remove one direction, so FilteredGraphView must
// continue to check which incidences remain visible.
protocol PairedEdgeView: PairedEdgeList {
    associatedtype Base: PairedEdgeList where Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension PairedEdgeView {
    func opposite(of edge: EdgeDescriptor) -> EdgeDescriptor { base.opposite(of: edge) }
}

extension ReversedGraphView: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList & BidirectionalGraph {}
extension MemoizedGraph: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension OrderedIncidences: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension IncomingEdgeIndex: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension ComputedVertexPropertyGraph: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension ComputedEdgePropertyGraph: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension BipartiteGraphView: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension CancellableGraphView: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension InducedSubgraph: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension SelectedEdges: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension MinimumSpanningForest: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
extension MinimumSpanningTree: PairedEdgeView, PairedEdgeList where Base: PairedEdgeList {}
