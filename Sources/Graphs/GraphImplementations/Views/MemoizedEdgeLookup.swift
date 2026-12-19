// A sorted view answers lookup by materializing its entire outgoing row.
// A custom index may choose a different parallel edge. A lazy filter may
// stop at the first match. Only use the cache for known full-row lookups.
private protocol OrderedLookup {
    static var usesIncomingRow: Bool { get }
}

extension OrderedIncidences: OrderedLookup {
    fileprivate static var usesIncomingRow: Bool { false }
}

extension ReversedGraphView: OrderedLookup where Base: OrderedLookup {
    fileprivate static var usesIncomingRow: Bool { !Base.usesIncomingRow }
}

private protocol ForwardingLookup: OrderedLookup {
    associatedtype Base: OrderedLookup
}

extension ForwardingLookup {
    static var usesIncomingRow: Bool { Base.usesIncomingRow }
}

extension ComputedEdgePropertyGraph: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}
extension ComputedVertexPropertyGraph: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}
extension CancellableGraphView: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}
extension BipartiteGraphView: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}
extension DAGView: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}
extension MemoizedGraph: ForwardingLookup, OrderedLookup where Base: OrderedLookup {}

@usableFromInline
struct MemoizedEdgeLookup {
    @usableFromInline let usesIncomingRow: Bool
    @usableFromInline let cancellation: GraphCancellation

    @usableFromInline
    init?<G: Graph>(_ type: G.Type, capacity: Int?) {
        guard capacity != 0, let order = type as? any OrderedLookup.Type else { return nil }
        usesIncomingRow = order.usesIncomingRow
        cancellation = GraphCancellation(type)
    }
}
