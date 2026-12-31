/// A protocol for maximum matching algorithms on bipartite graphs.
public protocol MatchingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: BipartiteGraph & IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds the maximum matching in the bipartite graph.
    ///
    /// - Parameters:
    ///   - graph: The bipartite graph to find matching in
    ///   - observation: An optional algorithm observation
    /// - Returns: The maximum matching result
    func maximumMatching(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>

    /// Writes each pair in both directions and returns the number of pairs.
    func maximumMatching(
        in graph: Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Graph.VertexDescriptor, Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Event>?
    ) -> Int
}

/// Result of a maximum matching computation.
public struct MatchingResult<Vertex: Hashable, Edge> {
    /// The maximum matching size (number of matched pairs).
    public var matchingSize: Int { matching.matchingSize }

    /// The edges in the maximum matching.
    public var matchingEdges: [Edge] { matching.matchingEdges }

    /// The vertices that are matched (covered by the matching).
    public let matchedVertices: Set<Vertex>

    /// The vertices that are unmatched (not covered by the matching).
    public var unmatchedVertices: Set<Vertex> { matching.unmatchedVertices }

    /// The left partition vertices that are matched.
    public let matchedLeftVertices: Set<Vertex>

    /// The right partition vertices that are matched.
    public let matchedRightVertices: Set<Vertex>

    /// The left partition vertices that are unmatched.
    public let unmatchedLeftVertices: Set<Vertex>

    /// The right partition vertices that are unmatched.
    public let unmatchedRightVertices: Set<Vertex>

    @usableFromInline let matching: GeneralMatchingResult<Vertex, Edge>

    /// Creates a matching from graph edges, deriving the partitions and partner map.
    ///
    /// Reads the selected edges once in order, stopping at the first invalid pair.
    /// A missing, unlisted or already matched source stops the read before the destination.
    /// The edges may point in either direction. Each vertex must occur exactly once across
    /// the two partitions. Returns nil for repeated vertices, unresolved endpoints, edges
    /// within one partition, overlapping pairs or cancellation through a cancellable graph view.
    /// Reading the partitions stops at the first repeated vertex, including one listed on both sides.
    /// This checks the matching's structure using the partitions and endpoints alone.
    /// For equatable edge descriptors, use `verify(in:)` to check edge membership and maximum cardinality.
    @inlinable
    public init?<Graph: BipartiteGraph & IncidenceGraph>(matchingEdges: some Sequence<Edge>, in graph: Graph)
    where Graph.VertexDescriptor == Vertex, Graph.EdgeDescriptor == Edge {
        let cancellation = GraphCancellation(Graph.self)
        guard let left = try? Self.distinctVertices(graph.leftPartition(), cancellation: cancellation),
            let right = try? Self.distinctVertices(graph.rightPartition(), excluding: left, cancellation: cancellation)
        else { return nil }

        var pairs: [(left: Vertex, right: Vertex, edge: Edge)] = []
        var used = Set<Vertex>()
        for edge in cancellation.elements(matchingEdges) {
            guard let source = graph.source(of: edge),
                cancellation.checkedRead(used.insert(source).inserted) == true,
                let onLeft = cancellation.checkedRead(left.contains(source)),
                onLeft || cancellation.checkedRead(right.contains(source)) == true
            else { return nil }

            guard let destination = graph.destination(of: edge),
                cancellation.checkedRead((onLeft ? right : left).contains(destination)) == true,
                cancellation.checkedRead(used.insert(destination).inserted) == true
            else { return nil }
            let (a, b) = onLeft ? (source, destination) : (destination, source)
            pairs.append((a, b, edge))
        }
        guard !cancellation.hasRunOut else { return nil }

        guard cancellation.enabled else {
            self.init(pairs: pairs, left: left, right: right)
            return
        }
        self.init(validated: pairs, matched: used, left: left, right: right, cancellation: cancellation)
    }

    // Bulk set operations could keep hashing the rest of the graph after a vertex cancels the task.
    @inlinable
    init?(
        validated pairs: [(left: Vertex, right: Vertex, edge: Edge)],
        matched: Set<Vertex>,
        left: Set<Vertex>,
        right: Set<Vertex>,
        cancellation: GraphCancellation
    ) {
        var positions = [Vertex: Int](minimumCapacity: matched.count)
        var links: [SimpleEdge<Vertex>] = []
        var edges: [Edge] = []
        edges.reserveCapacity(pairs.count)
        links.reserveCapacity(pairs.count)
        for (index, pair) in pairs.enumerated() {
            positions[pair.left] = index
            guard !cancellation.hasRunOut else { return nil }
            positions[pair.right] = index
            guard !cancellation.hasRunOut else { return nil }
            edges.append(pair.edge)
            links.append(SimpleEdge(source: pair.left, destination: pair.right))
        }

        var unmatched = Set<Vertex>(minimumCapacity: left.count + right.count - matched.count)
        func split(_ side: Set<Vertex>) -> (matched: Set<Vertex>, free: Set<Vertex>)? {
            var selected = Set<Vertex>(minimumCapacity: pairs.count)
            var free = Set<Vertex>(minimumCapacity: side.count - pairs.count)
            for vertex in side {
                guard let paired = cancellation.checkedRead(matched.contains(vertex)) else { return nil }
                if paired {
                    selected.insert(vertex)
                } else {
                    free.insert(vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    unmatched.insert(vertex)
                }
                guard !cancellation.hasRunOut else { return nil }
            }
            return (selected, free)
        }
        guard let left = split(left), let right = split(right) else { return nil }
        matchedLeftVertices = left.matched
        matchedRightVertices = right.matched
        unmatchedLeftVertices = left.free
        unmatchedRightVertices = right.free
        matchedVertices = matched
        matching = GeneralMatchingResult(matchingEdges: edges, unmatchedVertices: unmatched, positions: positions, links: links)
    }

    // A set initializer would silently accept a repeated vertex. Each listing may be single-pass.
    @inlinable
    static func distinctVertices(
        _ input: @autoclosure () -> some Sequence<Vertex>,
        excluding other: Set<Vertex>? = nil,
        cancellation: GraphCancellation
    ) throws -> Set<Vertex> {
        try cancellation.check()
        let listing = input()
        var vertices = Set<Vertex>(minimumCapacity: listing.underestimatedCount)
        for vertex in listing {
            if let other {
                let overlaps = other.contains(vertex)
                try cancellation.check()
                guard !overlaps else { throw VerificationError.invalidPartition }
            }
            let inserted = vertices.insert(vertex).inserted
            try cancellation.check()
            guard inserted else { throw VerificationError.invalidPartition }
        }
        try cancellation.check()
        return vertices
    }

    /// Check if a vertex is matched.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: True if the vertex is matched
    @inlinable
    public func isMatched(_ vertex: Vertex) -> Bool {
        matchedVertices.contains(vertex)
    }

    /// Check if a vertex is unmatched.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: True if the vertex is unmatched
    @inlinable
    public func isUnmatched(_ vertex: Vertex) -> Bool {
        unmatchedVertices.contains(vertex)
    }

    /// Get the matching partner of a vertex.
    ///
    /// - Parameter vertex: The vertex to get the partner for
    /// - Returns: The matching partner, or nil if the vertex is unmatched.
    @inlinable
    public func partner(of vertex: Vertex) -> Vertex? { matching.partner(of: vertex) }
}

extension MatchingResult {
    @inlinable
    static var empty: Self { .init(pairs: [], left: [], right: []) }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        /// Creates the result of matching the given pairs of left and right vertices.
        @inlinable
        init(pairs: [(left: Vertex, right: Vertex, edge: Edge)], partitions: MatchingPartitions<Vertex>) {
            let cancellation = partitions.cancellation
            let left = partitions.left
            let right = partitions.right
            guard cancellation.enabled else {
                self.init(pairs: pairs, left: Set(left), right: Set(right))
                return
            }
            guard let left = try? Self.distinctVertices(left, cancellation: cancellation),
                let right = try? Self.distinctVertices(right, cancellation: cancellation),
                pairs.count <= left.count, pairs.count <= right.count
            else {
                self = .empty
                return
            }
            // Use the same interruptible index as a restored matching. Reserve space
            // for both partners so inserting a pair never rehashes the preceding pairs.
            var matched = Set<Vertex>(minimumCapacity: 2 * pairs.count)
            for pair in pairs {
                guard matched.insert(pair.left).inserted, !cancellation.hasRunOut,
                    matched.insert(pair.right).inserted, !cancellation.hasRunOut
                else {
                    self = .empty
                    return
                }
            }
            self = Self(validated: pairs, matched: matched, left: left, right: right, cancellation: cancellation) ?? .empty
        }

    #endif

    @inlinable
    init(pairs: [(left: Vertex, right: Vertex, edge: Edge)], left: Set<Vertex>, right: Set<Vertex>) {
        // Start with the larger partition so only the smaller one needs inserting.
        let vertices = left.count >= right.count ? left.union(right) : right.union(left)
        let matching = GeneralMatchingResult(vertices: vertices, pairs: pairs.map { ($0.left, $0.right, $0.edge) })
        let matched = matching.matchedVertices
        self.matching = matching
        matchedVertices = matched
        matchedLeftVertices = left.intersection(matched)
        matchedRightVertices = right.intersection(matched)
        unmatchedLeftVertices = left.subtracting(matched)
        unmatchedRightVertices = right.subtracting(matched)
    }
}

extension MatchingResult: Sendable where Vertex: Sendable, Edge: Sendable {}

extension MatchingResult: PropertyMap {
    /// The selected partner, or `nil` for an unmatched or unknown vertex.
    /// Use `isUnmatched(_:)` to distinguish a listed vertex without a partner.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(vertex: Vertex) -> Vertex? { partner(of: vertex) }
}

extension ObservedAlgorithm: MatchingAlgorithm where Base: MatchingAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func maximumMatching(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MatchingResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor> {
        withObservation(observation) { base, combined in base.maximumMatching(in: graph, observation: combined) }
    }

    @inlinable
    public func maximumMatching(
        in graph: Base.Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Int {
        withObservation(observation) { base, combined in base.maximumMatching(in: graph, storingPartnersIn: &partners, observation: combined) }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension BipartiteGraph where Self: IncidenceGraph {
    /// Pairs as many vertices as possible with Hopcroft–Karp or Hungarian assignment.
    ///
    /// Choose `.hopcroftKarp()` when every pair is equally good. To break ties between
    /// maximum matchings, use `.hungarian(minimizing:)` for costs or `.hungarian(maximizing:)`
    /// for scores. A bipartite view of a weighted graph can read either with `.value`.
    ///
    /// - Parameter algorithm: The strategy to use for the bipartite graph.
    /// - Returns: A maximum matching with the matched edges and each vertex’s partner, if any.
    @inlinable
    public func maximumMatching(using algorithm: some MatchingAlgorithm<Self>) -> MatchingResult<VertexDescriptor, EdgeDescriptor> {
        algorithm.maximumMatching(in: self, observation: nil)
    }

    /// Finds a maximum matching and replaces the partner of every graph vertex.
    /// Inside ``Graph/withTaskCancellation(_:)``, use the count and map only after the scope succeeds.
    /// Cancellation can interrupt a pair of writes. Earlier writes remain visible.
    @inlinable
    public func maximumMatching(
        storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>,
        using algorithm: some MatchingAlgorithm<Self>
    ) -> Int {
        algorithm.maximumMatching(in: self, storingPartnersIn: &partners, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension BipartiteGraph where Self: IncidenceGraph {
        /// Finds the maximum matching using Hopcroft-Karp algorithm as the default.
        /// This is the most efficient algorithm for maximum matching in bipartite graphs.
        ///
        /// - Returns: The maximum matching result
        @inlinable
        public func maximumMatching() -> MatchingResult<VertexDescriptor, EdgeDescriptor> {
            maximumMatching(using: .hopcroftKarp())
        }

        /// Writes partners in both directions using Hopcroft-Karp, with nil for unmatched vertices.
        /// Returns the number of matched pairs.
        @inlinable
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int {
            maximumMatching(storingPartnersIn: &partners, using: .hopcroftKarp())
        }
    }
#endif

extension MatchingAlgorithm {
    /// Finds a maximum matching without observing algorithm events.
    @inlinable
    public func maximumMatching(in graph: Graph) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        maximumMatching(in: graph, observation: nil)
    }

    /// Copies final partners without reading the graph again.
    @inlinable
    public func maximumMatching(
        in graph: Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Graph.VertexDescriptor, Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Event>?
    ) -> Int {
        let cancellation = GraphCancellation(Graph.self)
        guard let result = cancellation.checkedRead(maximumMatching(in: graph, observation: observation)) else { return 0 }
        return result.matching.writePartners(to: &partners, cancellation: cancellation)
    }
}
