/// A graph that stores one value per vertex, independent of its named properties.
///
/// Read a live vertex with `graph.storedValue(of: vertex)`. Use the optional key
/// subscript on ``KeyedGraph`` when the key might be missing. For named properties,
/// use ``VertexPropertyGraph``.
///
/// When the Serialization trait is enabled, the built-in formats include this
/// value automatically under `value`, except for `NoValue` and `Void`.
public protocol VertexValuedGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The value stored at a vertex. It can itself be optional.
    associatedtype VertexPayload

    /// Returns the stored value, including any stored `nil`.
    /// - Precondition: The vertex belongs to the graph.
    func storedValue(of vertex: VertexDescriptor) -> VertexPayload
}

extension KeyedGraph: VertexValuedGraph {
    @inlinable
    public func storedValue(of vertex: Key) -> VertexValue {
        guard let value = self[vertex] else { preconditionFailure("The vertex is not in the graph") }
        return value
    }
}

// Views that preserve vertex descriptors read values only for the vertices they expose.
// Keep the shared witness visible to clients that import a textual Swift interface.
@usableFromInline
protocol VertexValueView: VertexValuedGraph {
    // Swift 5.9 and 5.10 can reuse a less visible Base witness from another view protocol.
    associatedtype ValueSource: VertexValuedGraph where ValueSource.VertexDescriptor == VertexDescriptor
    var base: ValueSource { get }
}

extension VertexValueView {
    @inlinable
    public func storedValue(of vertex: VertexDescriptor) -> ValueSource.VertexPayload { base.storedValue(of: vertex) }
}

extension FilteredGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension ReversedGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension OrderedIncidences: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension MemoizedGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension IncomingEdgeIndex: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension InducedSubgraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension SelectedEdges: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension UndirectedGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension BipartiteGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension CancellableGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension ComputedVertexPropertyGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension ComputedEdgePropertyGraph: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension DAGView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension MinimumSpanningForest: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension MinimumSpanningTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension ForestIndex: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension IndexedRootedTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension IndexedTree: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}
extension MirroredBinaryForest: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension ComplementGraphView: VertexValueView, VertexValuedGraph where Base: VertexValuedGraph {}

    extension StateExpandedGraphView: VertexValuedGraph where Base: VertexValuedGraph {
        /// Every state at a location shares its stored vertex value.
        @inlinable
        public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload {
            base.storedValue(of: vertex.vertex)
        }
    }
#endif
