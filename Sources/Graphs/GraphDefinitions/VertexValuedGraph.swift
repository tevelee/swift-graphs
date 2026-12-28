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

// Keep the witnesses on the public conformances. SourceKit omits the reader
// on concrete views when an internal protocol supplies a shared default.
extension FilteredGraphView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension ReversedGraphView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension OrderedIncidences: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension MemoizedGraph: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension IncomingEdgeIndex: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension InducedSubgraph: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension SelectedEdges: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension UndirectedGraphView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension BipartiteGraphView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension CancellableGraphView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension ComputedVertexPropertyGraph: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension ComputedEdgePropertyGraph: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension DAGView: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension MinimumSpanningForest: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension MinimumSpanningTree: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension ForestIndex: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension IndexedRootedTree: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension IndexedTree: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}
extension MirroredBinaryForest: VertexValuedGraph where Base: VertexValuedGraph {
    @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension ComplementGraphView: VertexValuedGraph where Base: VertexValuedGraph {
        @inlinable public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload { base.storedValue(of: vertex) }
    }

    extension StateExpandedGraphView: VertexValuedGraph where Base: VertexValuedGraph {
        /// Every state at a location shares its stored vertex value.
        @inlinable
        public func storedValue(of vertex: VertexDescriptor) -> Base.VertexPayload {
            base.storedValue(of: vertex.vertex)
        }
    }
#endif
