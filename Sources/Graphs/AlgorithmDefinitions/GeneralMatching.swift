/// Finds the largest number of disjoint vertex pairs without assuming a bipartition.
public protocol GeneralMatchingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph whose edges define eligible pairs.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable

    /// Returns a maximum-cardinality matching. Each edge can pair its endpoints in either direction.
    func maximumMatching(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>
}

/// The selected original edges and the two-way partner relation, without left or right partitions.
public struct GeneralMatchingResult<Vertex: Hashable, Edge> {
    /// One original edge per matched pair.
    public let matchingEdges: [Edge]
    /// Vertices left without partners, including isolated vertices.
    public let unmatchedVertices: Set<Vertex>
    @usableFromInline let positions: [Vertex: Int]
    @usableFromInline let links: [SimpleEdge<Vertex>]
    @usableFromInline let matches: (@Sendable (Edge, Edge) -> Bool)?
    @usableFromInline let scope: MatchingScope?

    /// Creates a result from the vertex list and selected pairs.
    /// - Precondition: Each endpoint belongs to the graph and appears at most once. Each edge connects its two endpoints.
    @inlinable
    public init(vertices: some Sequence<Vertex>, pairs: [(first: Vertex, second: Vertex, edge: Edge)]) {
        var remaining = Set(vertices)
        var positions: [Vertex: Int] = [:]
        for (i, pair) in pairs.enumerated() {
            let (u, v, _) = pair
            let first = remaining.remove(u)
            let second = remaining.remove(v)
            precondition(first != nil && second != nil, "Pairs must use distinct vertices of the graph")
            positions[u] = i
            positions[v] = i
        }
        self.init(
            matchingEdges: pairs.map(\.edge),
            unmatchedVertices: remaining,
            positions: positions,
            links: pairs.map { SimpleEdge(source: $0.first, destination: $0.second) }
        )
    }

    /// Builds a two-way partner map from selected edges, preserving their order and orientation.
    ///
    /// Supply live descriptors. This checks the vertex list and endpoints only. It does not
    /// search for the edges in the graph or prove that the matching has maximum cardinality.
    /// Returns nil for missing or unlisted endpoints, loops, shared vertices or cancellation
    /// through a cancellable graph view. Vertices outside the selection remain unmatched.
    /// - Complexity: One vertex pass and at most two endpoint lookups per selected edge.
    ///   Expected O(V + P) time and space for V vertices and P pairs with constant-time lookups.
    @inlinable
    public init?<G: IncidenceGraph<Vertex, Edge> & VertexListGraph>(matchingEdges: some Sequence<Edge>, in graph: G) {
        let cancellation = GraphCancellation(G.self)
        guard !cancellation.hasRunOut else { return nil }
        var remaining = Set(cancellation.elements(graph.vertices()))
        var positions: [Vertex: Int] = [:]
        var edges: [Edge] = []
        var links: [SimpleEdge<Vertex>] = []
        for edge in cancellation.elements(matchingEdges) {
            guard let source = graph.source(of: edge), !cancellation.hasRunOut,
                remaining.remove(source) != nil, !cancellation.hasRunOut,
                let destination = graph.destination(of: edge), !cancellation.hasRunOut,
                remaining.remove(destination) != nil, !cancellation.hasRunOut
            else { return nil }
            positions[source] = edges.count
            guard !cancellation.hasRunOut else { return nil }
            positions[destination] = edges.count
            links.append(SimpleEdge(source: source, destination: destination))
            edges.append(edge)
        }
        guard !cancellation.hasRunOut else { return nil }
        self.init(matchingEdges: edges, unmatchedVertices: remaining, positions: positions, links: links)
    }

    @inlinable
    init(matchingEdges: [Edge], unmatchedVertices: Set<Vertex>, positions: [Vertex: Int], links: [SimpleEdge<Vertex>]) {
        // Open the optional conformance once, keeping the lookup path typed.
        func comparison<E: Equatable>(_: E.Type) -> (@Sendable (Edge, Edge) -> Bool)? {
            let equal: @Sendable (E, E) -> Bool = sameTreeEdge
            return equal as? (@Sendable (Edge, Edge) -> Bool)
        }
        if let type = Edge.self as? any Equatable.Type, let compare = comparison(type) {
            matches = compare
            scope = nil
        } else {
            matches = nil
            scope = MatchingScope()
        }
        self.positions = positions
        self.links = links
        self.matchingEdges = matchingEdges
        self.unmatchedVertices = unmatchedVertices
    }

    /// The number of pairs.
    @inlinable
    public var matchingSize: Int { matchingEdges.count }
    /// The vertices covered by the matching. Takes O(V) time.
    @inlinable
    public var matchedVertices: Set<Vertex> { Set(positions.keys) }

    /// Whether this vertex belongs to a selected pair. Unknown vertices return false.
    /// - Complexity: Expected O(1).
    @inlinable
    public func isMatched(_ vertex: Vertex) -> Bool { positions[vertex] != nil }

    /// Whether this vertex was listed but left without a partner. Unknown vertices return false.
    /// - Complexity: Expected O(1).
    @inlinable
    public func isUnmatched(_ vertex: Vertex) -> Bool { unmatchedVertices.contains(vertex) }

    /// Returns the other endpoint of the selected edge, or nil if unpaired.
    @inlinable
    public func partner(of vertex: Vertex) -> Vertex? {
        guard let i = positions[vertex] else { return nil }
        let edge = links[i]
        return edge.source == vertex ? edge.destination : edge.source
    }

    /// Copy the result without rereading the graph or building a second set of matched vertices.
    @inlinable
    func writePartners(to partners: inout some MutablePropertyMap<Vertex, Vertex?>, cancellation: GraphCancellation) -> Int {
        for vertex in unmatchedVertices {
            guard !cancellation.hasRunOut else { return 0 }
            partners[vertex] = nil
        }
        for pair in links {
            guard !cancellation.hasRunOut else { return 0 }
            partners[pair.source] = pair.destination
            guard !cancellation.hasRunOut else { return 0 }
            partners[pair.destination] = pair.source
        }
        return cancellation.hasRunOut ? 0 : matchingSize
    }
}

extension GeneralMatchingResult: Sendable where Vertex: Sendable, Edge: Sendable {}

extension GeneralMatchingResult: PropertyMap {
    /// The selected partner, or `nil` for an unmatched or unknown vertex.
    /// Use `isUnmatched(_:)` to distinguish a listed vertex without a partner.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(vertex: Vertex) -> Vertex? { partner(of: vertex) }
}

extension GeneralMatchingAlgorithm {
    /// Finds a maximum matching without observing events.
    @inlinable
    public func maximumMatching(in graph: Graph) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        maximumMatching(in: graph, observation: nil)
    }
}

extension ObservedAlgorithm: GeneralMatchingAlgorithm where Base: GeneralMatchingAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func maximumMatching(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GeneralMatchingResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor> {
        withObservation(observation) { base, combined in base.maximumMatching(in: graph, observation: combined) }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds disjoint pairs in a general graph with a strategy such as `.blossom()`.
    ///
    /// An edge allows a pair in either direction. The search ignores loops.
    /// For Hopcroft–Karp or Hungarian assignment, unwrap `bipartiteView()` and call
    /// `maximumMatching(using:)` on the view. A loop or odd cycle prevents a bipartition.
    @inlinable
    public func maximumMatching(using algorithm: some GeneralMatchingAlgorithm<Self>) -> GeneralMatchingResult<VertexDescriptor, EdgeDescriptor> {
        algorithm.maximumMatching(in: self)
    }

    /// Writes each pairing in both directions and clears unmatched vertices. Returns the number of pairs.
    /// Inside ``Graph/withTaskCancellation(_:)``, use the count and map only after the scope succeeds.
    /// Cancellation can interrupt a pair of writes. Earlier writes remain visible.
    @inlinable
    public func maximumMatching(
        storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>,
        using algorithm: some GeneralMatchingAlgorithm<Self>
    ) -> Int {
        let cancellation = GraphCancellation(Self.self)
        guard let result = cancellation.checkedRead(maximumMatching(using: algorithm)) else { return 0 }
        return result.writePartners(to: &partners, cancellation: cancellation)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        /// Finds a maximum matching with Edmonds' blossom algorithm. Bipartite graphs default to Hopcroft–Karp.
        ///
        /// To compare costs among maximum matchings, call `bipartiteView()` and use
        /// `.hungarian(minimizing:)` on the unwrapped view.
        @_disfavoredOverload
        @inlinable
        public func maximumMatching() -> GeneralMatchingResult<VertexDescriptor, EdgeDescriptor> {
            maximumMatching(using: .blossom())
        }

        /// Writes both partners of each pair and clears unmatched vertices. Returns the number of pairs.
        /// Like `maximumMatching()`, this uses Edmonds’ blossom algorithm unless the graph is known to be bipartite.
        /// Inside `withTaskCancellation`, read the map only after the scope succeeds. Cancellation can interrupt a pair of writes.
        @_disfavoredOverload
        @inlinable
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int {
            maximumMatching(storingPartnersIn: &partners, using: .blossom())
        }
    #endif
}
