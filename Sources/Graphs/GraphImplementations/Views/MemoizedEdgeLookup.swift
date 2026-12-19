// Only these views choose an edge in a known row order. Custom indexes
// can have a different tie rule and must keep their own lookup.
private protocol RowLookup {
    static var usesIncomingRow: Bool { get }
    static var isLazy: Bool { get }
}

private protocol FilterLookup: RowLookup {}
extension FilterLookup {
    static var usesIncomingRow: Bool { false }
    static var isLazy: Bool { true }
}

extension FilteredGraphView: FilterLookup, RowLookup {}
extension InducedSubgraph: FilterLookup, RowLookup {}
extension SelectedEdges: FilterLookup, RowLookup {}

extension OrderedIncidences: RowLookup {
    fileprivate static var isLazy: Bool { false }
    fileprivate static var usesIncomingRow: Bool { false }
}

extension ReversedGraphView: RowLookup where Base: RowLookup {
    fileprivate static var usesIncomingRow: Bool { !Base.usesIncomingRow }
    fileprivate static var isLazy: Bool { Base.isLazy }
}

private protocol ForwardingLookup: RowLookup {
    associatedtype Base: RowLookup
}

extension ForwardingLookup {
    static var usesIncomingRow: Bool { Base.usesIncomingRow }
    static var isLazy: Bool { Base.isLazy }
}

extension ComputedEdgePropertyGraph: ForwardingLookup, RowLookup where Base: RowLookup {}
extension ComputedVertexPropertyGraph: ForwardingLookup, RowLookup where Base: RowLookup {}
extension CancellableGraphView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension BipartiteGraphView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension DAGView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension MemoizedGraph: ForwardingLookup, RowLookup where Base: RowLookup {}

@usableFromInline
struct MemoizedEdgeLookup {
    @usableFromInline let usesIncomingRow: Bool
    @usableFromInline let isLazy: Bool
    @usableFromInline let cancellation: GraphCancellation

    @usableFromInline
    init?<G: Graph>(_ type: G.Type, capacity: Int?, projectsRows: Bool) {
        guard capacity != 0, let order = type as? any RowLookup.Type else { return nil }
        guard !order.isLazy || projectsRows else { return nil }
        isLazy = order.isLazy
        usesIncomingRow = order.usesIncomingRow
        cancellation = GraphCancellation(type)
    }
}
