// Endpoints and row queries may use an equal spelling of a vertex key.
// Only consult a known index. A general vertex listing can be single-pass.
private protocol IndexedEndpointKeys: Graph {
    func endpointLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)?
}

extension Graph {
    fileprivate func keyLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)? {
        func lookup<G: IndexedEndpointKeys>(_ graph: G) -> ((VertexDescriptor) -> VertexDescriptor?)? {
            guard let key = graph.endpointLookup(cancellation: cancellation) else { return nil }
            return key as? (VertexDescriptor) -> VertexDescriptor?
        }
        // Integer keys have only one representation for each value.
        guard VertexDescriptor.self != Int.self, let indexed = self as? any IndexedEndpointKeys else { return nil }
        return lookup(indexed)
    }
}

extension IndexedEndpointKeys where Self: VertexListGraph, VertexDescriptor: Hashable, Vertices == UniqueElements<VertexDescriptor> {
    func endpointLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)? {
        let keys = vertices()
        return { key in keys.firstIndex(of: key).map { keys[$0] } }
    }
}

extension InlineGraph: IndexedEndpointKeys {}
extension KeyedGraph: IndexedEndpointKeys {}

extension InducedSubgraph: IndexedEndpointKeys {
    fileprivate func endpointLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)? {
        { [selected] key in selected.firstIndex(of: key).map { selected[$0] } }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension CompleteGraph: IndexedEndpointKeys {
        fileprivate func endpointLookup(cancellation: GraphCancellation) -> ((Vertex) -> Vertex?)? {
            { vertex in
                if let index = sources.firstIndex(of: vertex) { return sources[index] }
                guard !cancellation.hasRunOut else { return nil }
                return destinations.firstIndex(of: vertex).map { destinations[$0] }
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension IndexedEndpointKeys where Self: TaskCancellationProduct, VertexDescriptor == Pair<Left.VertexDescriptor, Right.VertexDescriptor> {
        fileprivate func endpointLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)? {
            let first = left.keyLookup(cancellation: cancellation)
            let second = right.keyLookup(cancellation: cancellation)
            guard first != nil || second != nil else { return nil }
            let leftKey = first ?? { $0 }
            let rightKey = second ?? { $0 }
            return { pair in
                guard let a = leftKey(pair.first), !cancellation.hasRunOut, let b = rightKey(pair.second) else { return nil }
                return Pair(a, b)
            }
        }
    }

    extension CartesianProductGraph: IndexedEndpointKeys {}
    extension TensorProductGraph: IndexedEndpointKeys {}
    extension StrongProductGraph: IndexedEndpointKeys {}
    extension LexicographicProductGraph: IndexedEndpointKeys {}
#endif

private protocol ForwardingEndpointKeys: IndexedEndpointKeys {
    associatedtype Base: IndexedEndpointKeys where Base.VertexDescriptor == VertexDescriptor
    var base: Base { get }
}

extension ForwardingEndpointKeys {
    func endpointLookup(cancellation: GraphCancellation) -> ((VertexDescriptor) -> VertexDescriptor?)? {
        base.endpointLookup(cancellation: cancellation)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension ComplementGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
#endif

extension FilteredGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension ReversedGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension UndirectedGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension CancellableGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension MemoizedGraph: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension SelectedEdges: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension OrderedIncidences: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension IncomingEdgeIndex: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension ComputedVertexPropertyGraph: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension ComputedEdgePropertyGraph: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension BipartiteGraphView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}
extension DAGView: ForwardingEndpointKeys, IndexedEndpointKeys where Base: IndexedEndpointKeys {}

extension FilteredGraphView {
    @usableFromInline
    static func endpointRule(in base: Base, matching keep: @escaping (VertexDescriptor) -> Bool) -> (VertexDescriptor) -> Bool {
        let cancellation = GraphCancellation(Base.self)
        guard let key = base.keyLookup(cancellation: cancellation) else { return keep }
        return { vertex in
            guard !cancellation.hasRunOut, let stored = key(vertex), !cancellation.hasRunOut else { return false }
            return keep(stored)
        }
    }
}
