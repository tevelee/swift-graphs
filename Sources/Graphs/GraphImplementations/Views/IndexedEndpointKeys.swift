// Endpoints and row queries may use an equal spelling of a vertex key.
// Only consult a known index. A general vertex listing can be single-pass.
private protocol IndexedEndpointKeys: Graph {
    func storedKey(for vertex: VertexDescriptor) -> VertexDescriptor?
}

extension IndexedEndpointKeys where Self: VertexListGraph, VertexDescriptor: Hashable, Vertices == UniqueElements<VertexDescriptor> {
    func storedKey(for vertex: VertexDescriptor) -> VertexDescriptor? {
        let keys = vertices()
        return keys.firstIndex(of: vertex).map { keys[$0] }
    }
}

extension InlineGraph: IndexedEndpointKeys {}
extension KeyedGraph: IndexedEndpointKeys {}

extension InducedSubgraph: IndexedEndpointKeys {
    fileprivate func storedKey(for vertex: VertexDescriptor) -> VertexDescriptor? {
        selected.firstIndex(of: vertex).map { selected[$0] }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension CompleteGraph: IndexedEndpointKeys {
        fileprivate func storedKey(for vertex: Vertex) -> Vertex? {
            if let index = sources.firstIndex(of: vertex) { return sources[index] }
            return destinations.firstIndex(of: vertex).map { destinations[$0] }
        }
    }
#endif

private protocol ForwardingEndpointKeys: IndexedEndpointKeys {
    associatedtype Base: IndexedEndpointKeys where Base.VertexDescriptor == VertexDescriptor
    var base: Base { get }
}

extension ForwardingEndpointKeys {
    func storedKey(for vertex: VertexDescriptor) -> VertexDescriptor? { base.storedKey(for: vertex) }
}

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
        func lookup<G: IndexedEndpointKeys>(_ graph: G) -> ((VertexDescriptor) -> VertexDescriptor?)? {
            graph.storedKey(for:) as? (VertexDescriptor) -> VertexDescriptor?
        }
        // Integer keys have only one representation for each value.
        guard VertexDescriptor.self != Int.self, let indexed = base as? any IndexedEndpointKeys, let key = lookup(indexed) else { return keep }
        let cancellation = GraphCancellation(Base.self)
        return { vertex in
            guard !cancellation.hasRunOut, let stored = key(vertex), !cancellation.hasRunOut else { return false }
            return keep(stored)
        }
    }
}
