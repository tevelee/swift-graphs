// A selection must validate both endpoints before returning either one.
// Asking a previous selection for them separately doubles the work at each layer.
protocol SelectedEndpoints: IncidenceGraph {
    // A view that changes row order can still reject a hidden endpoint
    // before consuming any incidences.
    var endpointRule: (VertexDescriptor) -> Bool { get }

    // Prepare for a narrower symmetry check. Return true when every pair is
    // known to survive and no check is needed.
    func prepareSelectedPairs() -> Bool
    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)?
}

// A free function needs no capture of the graph or its metatype.
@Sendable
private func readEndpoints<G: SelectedEndpoints>(
    _ graph: G,
    _ edge: G.EdgeDescriptor
) -> (source: G.VertexDescriptor, destination: G.VertexDescriptor)? {
    graph.visibleEndpoints(of: edge)
}

// Check the base type once at construction. Ordinary graphs keep the direct,
// source-first path, including the early return for an excluded source.
@usableFromInline
struct EndpointSelection<Base: IncidenceGraph>: Sendable {
    @usableFromInline
    typealias Reader = @Sendable (Base, Base.EdgeDescriptor) -> (source: Base.VertexDescriptor, destination: Base.VertexDescriptor)?

    @usableFromInline let readPair: Reader?

    @usableFromInline
    init() {
        // Open the metatype once. The reader captures no graph or query state.
        func reader<G: SelectedEndpoints>(for _: G.Type) -> Reader? {
            let read: EndpointSelection<G>.Reader = readEndpoints
            return read as? Reader
        }
        if let nested = Base.self as? any SelectedEndpoints.Type {
            readPair = reader(for: nested)
        } else {
            readPair = nil
        }
    }

    @inlinable
    func resolve(
        _ edge: Base.EdgeDescriptor,
        in base: Base,
        including keep: (Base.VertexDescriptor) -> Bool
    ) -> (source: Base.VertexDescriptor, destination: Base.VertexDescriptor)? {
        if let readPair {
            guard let pair = readPair(base, edge), keep(pair.source), keep(pair.destination) else { return nil }
            return pair
        }
        guard let source = base.source(of: edge), keep(source),
            let destination = base.destination(of: edge), keep(destination)
        else { return nil }
        return (source, destination)
    }
}

extension IncidenceGraph {
    @usableFromInline
    func excludesEndpoint(from source: VertexDescriptor, to destination: VertexDescriptor) -> Bool {
        guard let selection = self as? any SelectedEndpoints else { return false }
        return excludesEndpoint(from: source, to: destination, in: selection)
    }

    func excludesEndpoint<G: SelectedEndpoints>(from source: VertexDescriptor, to destination: VertexDescriptor, in selection: G) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut, let keep = selection.endpointRule as? (VertexDescriptor) -> Bool else { return true }
        return !keep(source) || cancellation.hasRunOut || !keep(destination) || cancellation.hasRunOut
    }

    // Asking a filter for its exact symmetry can consume a vertex list or rows
    // outside a narrower selection. Only consult the original graph directly.
    func prepareIncidencePairs() -> Bool {
        (self as? any SelectedEndpoints)?.prepareSelectedPairs() ?? isUndirected
    }
}

extension FilteredGraphView {
    var endpointRule: (VertexDescriptor) -> Bool { includeEndpoint }
}

extension InducedSubgraph: SelectedEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { view.includeEndpoint }
    func prepareSelectedPairs() -> Bool { base.prepareIncidencePairs() }
}
extension SelectedEdges {
    var endpointRule: (VertexDescriptor) -> Bool { view.includeEndpoint }
    func prepareSelectedPairs() -> Bool { base.prepareIncidencePairs() }
}

extension ReversedGraphView: SelectedEndpoints where Base: BidirectionalGraph & SelectedEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { base.endpointRule }
    func prepareSelectedPairs() -> Bool { base.prepareSelectedPairs() }

    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        guard let pair = base.visibleEndpoints(of: edge) else { return nil }
        return (pair.destination, pair.source)
    }
}

extension UndirectedGraphView: SelectedEndpoints where Base: SelectedEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { base.endpointRule }
    func prepareSelectedPairs() -> Bool { true }

    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        guard let pair = base.visibleEndpoints(of: edge.base) else { return nil }
        return edge.flipped ? (pair.destination, pair.source) : pair
    }
}

// These views preserve descriptors, orientation and membership.
private protocol ForwardingEndpoints: SelectedEndpoints {
    associatedtype Base: SelectedEndpoints where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { base.endpointRule }
    func prepareSelectedPairs() -> Bool { base.prepareSelectedPairs() }

    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        base.visibleEndpoints(of: edge)
    }
}

extension MemoizedGraph: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { readingBase.endpointRule }

    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        readingBase.visibleEndpoints(of: edge)
    }
}

extension IncomingEdgeIndex: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension OrderedIncidences: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension ComputedEdgePropertyGraph: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension ComputedVertexPropertyGraph: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension CancellableGraphView: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {
    var endpointRule: (VertexDescriptor) -> Bool { readingBase.endpointRule }

    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        readingBase.visibleEndpoints(of: edge)
    }
}
extension BipartiteGraphView: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension DAGView: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
extension MirroredBinaryForest: ForwardingEndpoints, SelectedEndpoints where Base: SelectedEndpoints {}
