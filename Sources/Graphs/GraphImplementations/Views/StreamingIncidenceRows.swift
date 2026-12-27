// These graphs compute a degree by counting a lazy row. A source or sink
// query needs only the first visible incidence. Keep the degree requirement
// for other graphs, including those with stored counts or sorted rows.
@usableFromInline
protocol StreamingIncidenceRows: IncidenceGraph {}

extension LazyIncidenceGraph: StreamingIncidenceRows {}
extension LazyIncidenceGraph.WithVertices: StreamingIncidenceRows {}
extension FilteredGraphView: StreamingIncidenceRows {}
extension InducedSubgraph: StreamingIncidenceRows {}
extension SelectedEdges: StreamingIncidenceRows {}
extension ReversedGraphView: StreamingIncidenceRows where Base: BidirectionalGraph & StreamingIncidenceRows {}
extension CancellableGraphView: StreamingIncidenceRows where Base: StreamingIncidenceRows {}
extension ComputedEdgePropertyGraph: StreamingIncidenceRows where Base: StreamingIncidenceRows {}
extension ComputedVertexPropertyGraph: StreamingIncidenceRows where Base: StreamingIncidenceRows {}
extension BipartiteGraphView: StreamingIncidenceRows where Base: StreamingIncidenceRows {}
extension DAGView: StreamingIncidenceRows where Base: StreamingIncidenceRows {}

extension IncidenceGraph {
    @inlinable
    func rowIsEmpty<Row: Sequence>(_ row: @autoclosure () -> Row, degree: @autoclosure () -> Int) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard Self.self is any StreamingIncidenceRows.Type else {
            return cancellation.readCount(degree()) == 0
        }
        guard let edges = cancellation.checkedRead(row()) else { return false }
        if let collection = edges as? any Collection {
            return collection.isEmpty && !cancellation.hasRunOut
        }
        var iterator = edges.makeIterator()
        return !cancellation.hasRunOut && iterator.next() == nil && !cancellation.hasRunOut
    }
}
